`uvm_analysis_imp_decl(_instr)
`uvm_analysis_imp_decl(_rst)

class predictor extends uvm_component;
    `uvm_component_utils(predictor)

    // Analysis imps
    uvm_analysis_imp_instr#(instruction_seq_item, predictor) instr_imp;
    uvm_analysis_imp_rst  #(reset_item,           predictor) rst_imp;

    // Analysis ports to scoreboard
    uvm_analysis_port#(data_seq_item)     data_ap;
    uvm_analysis_port#(reg_file_seq_item) rf_ap;

    shadow_data_memory shadow_data_mem;

    // Model State
    bit [31:0] target_address;
    bit [31:0] predicted_load_data;
    bit in_reset;
    
    // Shadow Register File to track 32-bit register contents
    bit [31:0] shadow_reg_file [32];

    function new(string name = "predictor", uvm_component parent=null);
        super.new(name, parent);
    endfunction

    virtual function automatic void build_phase(uvm_phase phase);
        super.build_phase(phase);
        instr_imp = new("instr_imp", this);
        data_ap   = new("data_ap",   this);
        rf_ap     = new("rf_ap",     this);
        rst_imp   = new("rst_imp",   this);

        shadow_data_mem = new();
    endfunction

    function automatic bit has_rd(input instr_e op);
        return !(op inside {SB, SH, SW, BEQ, BNE, BLT, BGE, BLTU, BGEU, ILLEGAL});
    endfunction

    // Instruction handler
    virtual function automatic void write_instr(instruction_seq_item item);
        instr_t data;
        instr_e op;
        instr_group_e group;
        data_seq_item data_txn;
        reg_file_seq_item exp_rf;

        bit [31:0] sign_extended_imm;
        bit [31:0] rs1_value;
        bit [31:0] rs2_value;
        bit [31:0] res;
        logic [4:0] rd, rs1, rs2;
        logic [4:0] shamt;

        if (in_reset) return;

        data.raw = item.data;
        op       = decode_instr(data.raw);
        group    = classify_group(op);

        // Decode register addresses and immediate based on format
        rd  = data.r_type.rd;
        rs1 = data.r_type.rs1;
        rs2 = data.r_type.rs2;

        rs1_value = (rs1 < 32) ? shadow_reg_file[rs1] : 32'b0;
        rs2_value = (rs2 < 32) ? shadow_reg_file[rs2] : 32'b0;

        // -------------------------------------------------------------
        // 1. Simulate Memory Bus (LSU) for LOAD and STORE
        // -------------------------------------------------------------
        if (group inside {LOAD, STORE}) begin
            data_seq_item data_txn, data_txn2;
            logic [1:0] offset;
            bit is_misaligned;

            if (group == LOAD) begin
                sign_extended_imm = {{20{data.i_type.imm_11_0[11]}}, data.i_type.imm_11_0};
            end else begin
                sign_extended_imm = {{20{data.s_type.imm_11_5[6]}}, data.s_type.imm_11_5, data.s_type.imm_4_0};
            end

            target_address = rs1_value + sign_extended_imm;
            offset         = target_address[1:0];

            is_misaligned = ((op inside {LW, SW}) && (offset != 2'b00)) ||
                            ((op inside {LH, LHU, SH}) && (offset == 2'b11));

            predicted_load_data = shadow_data_mem.execute_lsu(op, target_address, rs2_value);

            if (group == LOAD) begin
                res = predicted_load_data;
            end

            if (is_misaligned) begin
                // Transfer 1 (lower bytes)
                data_txn = data_seq_item::type_id::create("data_txn");
                data_txn.addr  = target_address;
                data_txn.we    = (op inside {SB, SH, SW});
                data_txn.be    = (op inside {LW, SW}) ? (4'b1111 << offset) & 4'b1111 : 4'b1000;
                data_txn.wdata = data_txn.we ? rs2_value : 32'b0;
                data_ap.write(data_txn);
                `uvm_info("PRED", $sformatf("Predicted Misaligned LSU Txn 1: %s", data_txn.convert2string()), UVM_NONE)

                // Transfer 2 (upper bytes at next aligned word)
                data_txn2 = data_seq_item::type_id::create("data_txn2");
                data_txn2.addr  = (target_address & 32'hFFFF_FFFC) + 4;
                data_txn2.we    = (op inside {SB, SH, SW});
                data_txn2.be    = (op inside {LW, SW}) ? (4'b1111 >> (4 - offset)) : 4'b0001;
                data_txn2.wdata = data_txn2.we ? rs2_value : 32'b0;
                data_ap.write(data_txn2);
                `uvm_info("PRED", $sformatf("Predicted Misaligned LSU Txn 2: %s", data_txn2.convert2string()), UVM_NONE)
            end else begin
                data_txn = data_seq_item::type_id::create("data_txn");
                data_txn.addr  = target_address;
                data_txn.we    = (op inside {SB, SH, SW});
                data_txn.be    = get_byte_enable(op, offset);
                data_txn.wdata = data_txn.we ? rs2_value : 32'b0;
                data_ap.write(data_txn);
                `uvm_info("PRED", $sformatf("Predicted LSU Txn: %s", data_txn.convert2string()), UVM_NONE)
            end
        end
        // -------------------------------------------------------------
        // 2. Simulate ALU, Shifts, and Other Computational Instructions
        // -------------------------------------------------------------
        else if (group == ALU_I) begin
            sign_extended_imm = {{20{data.i_type.imm_11_0[11]}}, data.i_type.imm_11_0};
            case (op)
                ADDI:  res = rs1_value + sign_extended_imm;
                SLTI:  res = ($signed(rs1_value) < $signed(sign_extended_imm)) ? 32'd1 : 32'd0;
                SLTIU: res = ($unsigned(rs1_value) < $unsigned(sign_extended_imm)) ? 32'd1 : 32'd0;
                XORI:  res = rs1_value ^ sign_extended_imm;
                ORI:   res = rs1_value | sign_extended_imm;
                ANDI:  res = rs1_value & sign_extended_imm;
                default: res = 32'b0;
            endcase
        end
        else if (group == SHIFT) begin
            shamt = (op inside {SLLI, SRLI, SRAI}) ? data.r_type.rs2 : rs2_value[4:0];
            case (op)
                SLLI, SLL: res = rs1_value << shamt;
                SRLI, SRL: res = rs1_value >> shamt;
                SRAI, SRA: res = $signed(rs1_value) >>> shamt;
                default:   res = 32'b0;
            endcase
        end
        else if (group == ALU_R) begin
            case (op)
                ADD:  res = rs1_value + rs2_value;
                SUB:  res = rs1_value - rs2_value;
                SLT:  res = ($signed(rs1_value) < $signed(rs2_value)) ? 32'd1 : 32'd0;
                SLTU: res = ($unsigned(rs1_value) < $unsigned(rs2_value)) ? 32'd1 : 32'd0;
                XOR:  res = rs1_value ^ rs2_value;
                OR:   res = rs1_value | rs2_value;
                AND:  res = rs1_value & rs2_value;
                default: res = 32'b0;
            endcase
        end
        else if (group == UPPER) begin
            if (op == LUI)
                res = {data.u_type.imm_31_12, 12'b0};
            else // AUIPC
                res = item.addr + {data.u_type.imm_31_12, 12'b0};
        end
        else if (group == MULDIV) begin
            if (op == MUL) res = rs1_value * rs2_value;
            else res = 32'b0;
        end
        else if (group == JUMP) begin
            res = item.addr + 4; // Return address
        end

        // -------------------------------------------------------------
        // 3. Update Register File State & Send Expected Output to SCB
        // -------------------------------------------------------------
        if (has_rd(op) && (rd != 5'b0)) begin
            shadow_reg_file[rd] = res;

            exp_rf = reg_file_seq_item::type_id::create("exp_rf");
            if (group == LOAD) begin
                exp_rf.we_a    = 1'b1;
                exp_rf.waddr_a = rd;
                exp_rf.wdata_a = res;
            end else begin
                exp_rf.we_b    = 1'b1;
                exp_rf.waddr_b = rd;
                exp_rf.wdata_b = res;
            end

            rf_ap.write(exp_rf);
            `uvm_info("PRED_RF", $sformatf("Predicted RegFile Write: %s -> R[%0d] = 0x%08h", op.name(), rd, res), UVM_HIGH)
        end

        shadow_reg_file[0] = 32'b0;
    endfunction

    // Reset handler
    virtual function void write_rst(reset_item rst_item);
        if (rst_item.reset_state == 1'b0) begin
            in_reset = 1'b1;
            shadow_data_mem.flush_memory();
            foreach (shadow_reg_file[i]) 
                shadow_reg_file[i] = '0;
            target_address = '0;
            predicted_load_data = '0;
            `uvm_info("PRED_RST", "Predictor state cleared due to async reset", UVM_NONE)
        end else begin
            in_reset = 1'b0;
        end
    endfunction

endclass : predictor