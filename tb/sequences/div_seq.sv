class instruction_seq_div extends uvm_sequence#(instruction_seq_item);
    `uvm_object_utils(instruction_seq_div)

    int num_txns;
    int completed_txns;

    static int lzc_sweep_idx = 0;

    rand bit [31:0] dividend_val;
    rand bit [31:0] divisor_val;
    rand int        lzc_bin;
    rand bit [4:0]  rs1_reg;
    rand bit [4:0]  rs2_reg;
    rand bit [4:0]  rd_reg;
    rand instr_e    div_op;

    constraint div_payload_c {
        lzc_bin dist {
            0        := 15,
            1        := 15,
            8        := 15,
            16       := 15,
            31       := 15,
            32       := 15,
            [2:7]    :/ 5,
            [9:15]   :/ 5,
            [17:30]  :/ 5
        };

        if (lzc_bin == 32) {
            divisor_val == 32'h0000_0000;
        } else if (lzc_bin == 0) {
            divisor_val dist {
                32'hFFFF_FFFF                   := 40, 
                32'h8000_0000                   := 40, 
                [32'h8000_0001 : 32'hFFFF_FFFE] :/ 20  
            };
        } else if (lzc_bin == 1) {
            divisor_val dist {
                32'h7FFF_FFFF                   := 50, 
                [32'h4000_0000 : 32'h7FFF_FFFE] :/ 50  
            };
        } else {
            divisor_val[31 - lzc_bin] == 1'b1;
            foreach (divisor_val[k]) {
                if (k > (31 - lzc_bin)) {
                    divisor_val[k] == 1'b0;
                }
            }
        }

        dividend_val dist {
            32'h0000_0000                   := 10,
            32'h0000_0001                   := 10,
            32'hFFFF_FFFF                   := 10,
            32'h8000_0000                   := 10,
            32'h7FFF_FFFF                   := 10,
            [32'h0000_0002 : 32'h7FFF_FFFE] :/ 25,
            [32'h8000_0001 : 32'hFFFF_FFFE] :/ 25
        };

        div_op inside {DIV, DIVU, REM, REMU};

        rs1_reg inside {[5'd1:5'd31]};
        rs2_reg inside {[5'd1:5'd31]};
        rd_reg  inside {[5'd0:5'd31]};
        rs1_reg != rs2_reg;
    }

    constraint solve_lzc_c {
        solve lzc_bin before divisor_val;
    }

    function new(string name = "instruction_seq_div");
        super.new(name);
    endfunction : new

    function automatic void split_li(
        input  bit [31:0] value,
        output bit [19:0] upper_imm,
        output bit [11:0] lower_imm
    );
        bit [31:0] rounded;

        rounded   = value + 32'h0000_0800;
        upper_imm = rounded[31:12];
        lower_imm = value[11:0];
    endfunction : split_li

    task automatic randomize_payload();
        if (!this.randomize(
            lzc_bin,
            dividend_val,
            divisor_val,
            rs1_reg,
            rs2_reg,
            rd_reg,
            div_op
        )) begin
            `uvm_fatal(
                "PAYLOAD_RANDOMIZE_FAIL",
                "Failed to randomize DIV payload"
            )
        end
    endtask : randomize_payload

    task automatic send_lui(
        input bit [4:0]  rd,
        input bit [19:0] upper_imm
    );
        instruction_seq_item item;

        item = instruction_seq_item::type_id::create("lui_item");

        start_item(item);

        if (!item.randomize() with {
            group == UPPER;
            op == LUI;

            data.raw[11:7]  == local::rd;
            data.raw[31:12] == local::upper_imm;
        }) begin
            `uvm_fatal("RANDOMIZE_FAIL", "Failed to randomize LUI")
        end

        finish_item(item);
        completed_txns++;
    endtask : send_lui

    task automatic send_addi(
        input bit [4:0]  rd,
        input bit [4:0]  rs1,
        input bit [11:0] lower_imm
    );
        instruction_seq_item item;

        item = instruction_seq_item::type_id::create("addi_item");

        start_item(item);

        if (!item.randomize() with {
            group == ALU_I;
            op == ADDI;

            data.i_type.rd       == local::rd;
            data.i_type.rs1      == local::rs1;
            data.i_type.imm_11_0 == local::lower_imm;
        }) begin
            `uvm_fatal("RANDOMIZE_FAIL", "Failed to randomize ADDI")
        end

        finish_item(item);
        completed_txns++;
    endtask : send_addi

    task automatic load_reg(
        input bit [4:0]  reg_idx,
        input bit [31:0] val
    );
        bit [19:0] upper_imm;
        bit [11:0] lower_imm;

        if (reg_idx == 5'd0) return;

        split_li(val, upper_imm, lower_imm);
        send_lui(reg_idx, upper_imm);
        send_addi(reg_idx, reg_idx, lower_imm);
    endtask : load_reg

    task automatic send_div_op(
        input instr_e   op_sel,
        input bit [4:0] rd,
        input bit [4:0] rs1,
        input bit [4:0] rs2
    );
        instruction_seq_item item;

        item = instruction_seq_item::type_id::create("div_item");

        start_item(item);

        if (!item.randomize() with {
            group == MULDIV;
            op == local::op_sel;

            data.r_type.rd  == local::rd;
            data.r_type.rs1 == local::rs1;
            data.r_type.rs2 == local::rs2;
        }) begin
            `uvm_fatal("RANDOMIZE_FAIL", "Failed to randomize DIV op")
        end

        finish_item(item);
        completed_txns++;
    endtask : send_div_op

    virtual task body();
        int lzc_targets[6] = '{0, 1, 8, 16, 31, 32};
        bit [31:0] ext_vals[4] = '{32'h0000_0000, 32'h7FFF_FFFF, 32'h8000_0000, 32'hFFFF_FFFF}; 
        instr_e div_ops[4] = '{DIV, DIVU, REM, REMU};
        int op_i, lzc_i, target_lzc;
        static int ext_idx = 0; 
        bit [31:0] dir_divisor;

        completed_txns = 0;

        // Directed sweep across DIV/DIVU/REM/REMU x leading-zero-count bins {0, 1, 8, 16, 31, 32} (24 combinations)
        while (lzc_sweep_idx < 24 && completed_txns < num_txns) begin
            op_i       = lzc_sweep_idx / 6;
            lzc_i      = lzc_sweep_idx % 6;
            target_lzc = lzc_targets[lzc_i];
            lzc_sweep_idx++;

            randomize_payload();
            if (target_lzc == 32)
                dir_divisor = 32'h0000_0000;
            else if (target_lzc == 31)
                dir_divisor = 32'h0000_0001;
            else
                dir_divisor = (32'h1 << (31 - target_lzc)) | (divisor_val & ((32'h1 << (31 - target_lzc)) - 1));

            load_reg(5'd1, dividend_val);
            load_reg(5'd2, dir_divisor);
            send_div_op(div_ops[op_i], 5'd3, 5'd1, 5'd2);
        end

        // Directed extremes & zero matrix across DIV/DIVU/REM/REMU (4 * 4 * 4 = 64 combinations) 
        while (ext_idx < 64 && completed_txns < num_txns) begin 
            int e_op = (ext_idx % 64) / 16;                     
            int e_i  = (ext_idx % 16) / 4;                      
            int e_j  = ext_idx % 4;                             
            ext_idx++;                                          
            load_reg(5'd1, ext_vals[e_i]);                      
            load_reg(5'd2, ext_vals[e_j]);                      
            send_div_op(div_ops[e_op], 5'd3, 5'd1, 5'd2);       
        end                                                     

        // Randomized DIV/DIVU/REM/REMU with leading-zero sweep (latency 3..35 cycles) and random operands
        while (completed_txns < num_txns) begin
            if ((completed_txns % 15) == 0) begin               
                int e_op = (ext_idx % 64) / 16;                 
                int e_i  = (ext_idx % 16) / 4;                  
                int e_j  = ext_idx % 4;                         
                ext_idx++;                                      
                load_reg(5'd1, ext_vals[e_i]);                  
                load_reg(5'd2, ext_vals[e_j]);                  
                send_div_op(div_ops[e_op], 5'd3, 5'd1, 5'd2);   
            end else begin                                      
                randomize_payload();
                load_reg(rs1_reg, dividend_val);
                load_reg(rs2_reg, divisor_val);
                send_div_op(div_op, rd_reg, rs1_reg, rs2_reg);
            end                                                 
        end

        `uvm_info(
            "DIV_SEQ",
            $sformatf(
                "Completed DIV sequence; target=%0d, emitted=%0d instructions",
                num_txns,
                completed_txns
            ),
            UVM_MEDIUM
        )
    endtask : body

endclass : instruction_seq_div
