`uvm_analysis_imp_decl(_instr)
`uvm_analysis_imp_decl(_rst)
`uvm_analysis_imp_decl(_alu)

class predictor extends uvm_component;
    `uvm_component_utils(predictor)
    `uvm_analysis_imp_alu#(alu_seq_item, predictor) alu_imp;
    // Analysis imps
    uvm_analysis_imp_instr#(instruction_seq_item, predictor) instr_imp;
    uvm_analysis_imp_rst  #(reset_item,           predictor) rst_imp;

    // Analysis ports to scoreboard
    uvm_analysis_port#(data_seq_item)     data_ap;
    uvm_analysis_port#(reg_file_seq_item)   rf_ap;
    uvm_analysis_port#(mul_seq_item)       mul_ap;
    uvm_analysis_port#(alu_seq_item)       alu_ap;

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
        rst_imp   = new("rst_imp", this);
        data_ap   = new("data_ap", this);
        rf_ap     = new("rf_ap", this);
        mul_ap    = new("mul_ap", this);
        alu_ap    = new("alu_ap", this);
        alu_imp = new("alu_imp", this);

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
        mul_seq_item      exp_mul;
        alu_seq_item      exp_alu;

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

            // risc_lsu_06
            if (group == LOAD) begin
                sign_extended_imm = {{20{data.i_type.imm_11_0[11]}}, data.i_type.imm_11_0};
            end else begin
                sign_extended_imm = {{20{data.s_type.imm_11_5[6]}}, data.s_type.imm_11_5, data.s_type.imm_4_0};
            end

            target_address = rs1_value + sign_extended_imm;
            offset         = target_address[1:0];

            is_misaligned = ((op inside {LW, SW}) && (offset != 2'b00)) ||
                            ((op inside {LH, LHU, SH}) && offset[0]);

            predicted_load_data = shadow_data_mem.execute_lsu(op, target_address, rs2_value);

            // risc_lsu_07
            if (group == LOAD) begin
                res = predicted_load_data;
            end

            // risc_lsu_05
            if (is_misaligned) begin
                logic [3:0] txn1_be, txn2_be;

                // Transfer 1 (lower bytes)
                data_txn = data_seq_item::type_id::create("data_txn");
                data_txn.addr  = target_address;
                data_txn.we    = (op inside {SB, SH, SW});
                txn1_be        = (op inside {LW, SW}) ? ((4'b1111 << offset) & 4'b1111) :
                                 ((op inside {LH, LHU, SH}) ? (4'b0011 << offset) : 4'b0001);
                data_txn.be    = txn1_be;
                data_txn.wdata = data_txn.we ? align_store_data(rs2_value, txn1_be) : 32'b0;
                data_txn.rdata = data_txn.we ? 32'b0 : shadow_data_mem.read_bus_word(data_txn.addr);
                data_ap.write(data_txn);
                `uvm_info("PRED", $sformatf("Predicted Misaligned LSU Txn 1: %s", data_txn.convert2string()), UVM_NONE)

                // Transfer 2 (upper bytes at next aligned word)
                data_txn2 = data_seq_item::type_id::create("data_txn2");
                data_txn2.addr  = (target_address & 32'hFFFF_FFFC) + 4;
                data_txn2.we    = (op inside {SB, SH, SW});
                txn2_be        = (op inside {LW, SW}) ? ((4'b1111 >> (4 - offset)) & 4'b1111) :
                                 ((op inside {LH, LHU, SH}) ? (4'b0011 >> (2 - offset[1])) : 4'b0001);
                data_txn2.be    = txn2_be;
                data_txn2.wdata = data_txn2.we ? align_store_data(rs2_value, txn2_be) : 32'b0;
                data_txn2.rdata = data_txn2.we ? 32'b0 : shadow_data_mem.read_bus_word(data_txn2.addr);
                data_ap.write(data_txn2);
                `uvm_info("PRED", $sformatf("Predicted Misaligned LSU Txn 2: %s", data_txn2.convert2string()), UVM_NONE)
            end else begin
                data_txn = data_seq_item::type_id::create("data_txn");
                data_txn.addr  = target_address;
                data_txn.we    = (op inside {SB, SH, SW});
                data_txn.be    = get_byte_enable(op, offset);
                data_txn.wdata = data_txn.we ? rs2_value : 32'b0;
                data_txn.rdata = data_txn.we ? 32'b0 : shadow_data_mem.read_bus_word(data_txn.addr);
                data_ap.write(data_txn);
                `uvm_info("PRED", $sformatf("Predicted LSU Txn: %s", data_txn.convert2string()), UVM_NONE)
            end
        end
        // -------------------------------------------------------------
        // 2. Simulate ALU, Shifts, and Other Computational Instructions
        // -------------------------------------------------------------
        if (group == ALU_I) begin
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
        if (group == SHIFT) begin
            shamt = (op inside {SLLI, SRLI, SRAI}) ? data.r_type.rs2 : rs2_value[4:0];
            case (op)
                SLLI, SLL: res = rs1_value << shamt;
                SRLI, SRL: res = rs1_value >> shamt;
                SRAI, SRA: res = $signed(rs1_value) >>> shamt;
                default:   res = 32'b0;
            endcase
        end
        if (group == ALU_R) begin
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
        if (group == UPPER) begin
            if (op == LUI)
                res = {data.u_type.imm_31_12, 12'b0};
            else // AUIPC
                res = item.addr + {data.u_type.imm_31_12, 12'b0};
        end
        if (group == MULDIV) begin
            res = predict_mul(op, rs1_value, rs2_value);
            exp_mul            = mul_seq_item::type_id::create("exp_mul");
            exp_mul.instr      = data;
            exp_mul.op         = op;
            exp_mul.rd         = rd;
            exp_mul.pc         = item.addr;
            exp_mul.rs1_val    = rs1_value;
            exp_mul.rs2_val    = rs2_value;
            exp_mul.result     = res;
            exp_mul.wb_we      = 1'b1;
            exp_mul.wb_waddr   = {1'b0, rd};
            mul_ap.write(exp_mul);
        end
        if (group == JUMP) begin
            res = item.addr + 4; // Return address
        end

        if (group inside {ALU_R, ALU_I, SHIFT, UPPER, BRANCH, JUMP}) begin 
            logic [31:0] alu_res, alu_target; 
            logic        alu_cmp;             
            exp_alu                  = alu_seq_item::type_id::create("exp_alu"); 
            exp_alu.instr            = data;                                     
            exp_alu.op               = op;                                       
            exp_alu.rd               = rd;                                       
            exp_alu.pc               = item.addr;                                
            exp_alu.rs1_val          = rs1_value;                                
            exp_alu.rs2_val          = rs2_value;                                
            exp_alu.prediction_valid = alu_model_pkg::predict_alu(               
                op, data.raw, item.addr, rs1_value, rs2_value,                   
                alu_res, alu_target, alu_cmp                                     
            );                                                                   
            exp_alu.result           = alu_res;                                  
            exp_alu.jump_target      = alu_target;                               
            exp_alu.cmp_result       = alu_cmp;                                  
            exp_alu.wb_we            = !alu_model_pkg::is_branch(op);            
            exp_alu.wb_waddr         = {1'b0, rd};                               
            exp_alu.wb_data          = alu_res;                                  
            alu_ap.write(exp_alu);                                               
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

    virtual function logic [31:0] predict_mul(instr_e op, logic [31:0] rs1_val, logic [31:0] rs2_val);
        case (op)
            MUL   : return exp_mul   (rs1_val, rs2_val);
            MULH  : return exp_mulh  (rs1_val, rs2_val);
            MULHSU: return exp_mulhsu(rs1_val, rs2_val);
            MULHU : return exp_mulhu (rs1_val, rs2_val);
            DIV   : return exp_div   (rs1_val, rs2_val);
            DIVU  : return exp_divu  (rs1_val, rs2_val);
            REM   : return exp_rem   (rs1_val, rs2_val);
            REMU  : return exp_remu  (rs1_val, rs2_val);
            default: begin
                `uvm_error("PRED_MUL", $sformatf("predict_mul() called with non-RV32M op %s", op.name()))
                return 'x;
            end
        endcase
    endfunction

    // MUL: low 32 bits of rs1 * rs2
    function logic [31:0] exp_mul(logic [31:0] a, logic [31:0] b);
        logic [63:0] p;
        p = longint'($signed(a)) * longint'($signed(b));
        return p[31:0];
    endfunction

    // MULH: high 32 bits of signed * signed
    function logic [31:0] exp_mulh(logic [31:0] a, logic [31:0] b);
        logic [63:0] p;
        p = longint'($signed(a)) * longint'($signed(b));
        return p[63:32];
    endfunction

    // MULHSU: high 32 bits of signed rs1 * unsigned rs2
    function logic [31:0] exp_mulhsu(logic [31:0] a, logic [31:0] b);
        logic [63:0] p;
        p = longint'($signed(a)) * longint'({32'b0, b});
        return p[63:32];
    endfunction

    // MULHU: high 32 bits of unsigned * unsigned
    function logic [31:0] exp_mulhu(logic [31:0] a, logic [31:0] b);
        logic [63:0] p;
        p = {32'b0, a} * {32'b0, b};
        return p[63:32];
    endfunction

    // DIV: signed; /0 -> -1, overflow (-2^31 / -1) -> -2^31
    function logic [31:0] exp_div(logic [31:0] a, logic [31:0] b);
        if (b == 32'b0)                               return 32'hFFFF_FFFF;
        if (a == 32'h8000_0000 && b == 32'hFFFF_FFFF) return 32'h8000_0000;
        return $signed(a) / $signed(b);
    endfunction

    // DIVU: unsigned; /0 -> 2^32-1
    function logic [31:0] exp_divu(logic [31:0] a, logic [31:0] b);
        if (b == 32'b0) return 32'hFFFF_FFFF;
        return a / b;
    endfunction

    // REM: signed; %0 -> rs1, overflow -> 0
    function logic [31:0] exp_rem(logic [31:0] a, logic [31:0] b);
        if (b == 32'b0)                               return a;
        if (a == 32'h8000_0000 && b == 32'hFFFF_FFFF) return 32'b0;
        return $signed(a) % $signed(b);
    endfunction

    // REMU: unsigned; %0 -> rs1
    function logic [31:0] exp_remu(logic [31:0] a, logic [31:0] b);
        if (b == 32'b0) return a;
        return a % b;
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


    virtual function void write_alu(alu_seq_item item);
    alu_seq_item exp_item;

    if (in_reset)
        return;

    if (!$cast(exp_item, item.clone()))
        `uvm_fatal("ALU_COPY", "Clone failed")

    exp_item.prediction_valid = alu_model_pkg::predict_alu(
        item.op,
        item.instr.raw,
        item.pc,
        item.rs1_val,
        item.rs2_val,
        exp_item.result,
        exp_item.jump_target,
        exp_item.cmp_result
    );

    if (!exp_item.prediction_valid)
        `uvm_error("PRED_ALU", "ALU prediction failed")

    exp_item.wb_we    = !alu_model_pkg::is_branch(item.op);
    exp_item.wb_waddr = {1'b0, item.instr.r_type.rd};
    exp_item.wb_data  = exp_item.result;

    alu_ap.write(exp_item);
endfunction

    
endclass : predictor
