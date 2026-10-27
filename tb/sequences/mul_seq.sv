class instruction_seq_mul extends uvm_sequence#(instruction_seq_item);
    `uvm_object_utils(instruction_seq_mul)

    int num_txns;
    int completed_txns;

    static int corner_idx = 0;

    rand bit [31:0] operand_a_val;
    rand bit [31:0] operand_b_val;
    rand bit [4:0]  rs1_reg;
    rand bit [4:0]  rs2_reg;
    rand bit [4:0]  rd_reg;
    rand instr_e    mul_op;

    constraint mul_payload_c {
        operand_a_val dist {
            32'h0000_0000                       := 15,
            32'h0000_0001                       := 15,
            32'hFFFF_FFFF                       := 15,
            32'h8000_0000                       := 15,
            32'h7FFF_FFFF                       := 15,
            32'hAAAA_AAAA                       := 10,
            32'h5555_5555                       := 5,
            [32'h0000_0002 : 32'h7FFF_FFFE]     :/ 5,
            [32'h8000_0001 : 32'hFFFF_FFFE]     :/ 5
        };

        operand_b_val dist {
            32'h0000_0000                       := 15,
            32'h0000_0001                       := 15,
            32'hFFFF_FFFF                       := 15,
            32'h8000_0000                       := 15,
            32'h7FFF_FFFF                       := 15,
            32'hAAAA_AAAA                       := 10,
            32'h5555_5555                       := 5,
            [32'h0000_0002 : 32'h7FFF_FFFE]     :/ 5,
            [32'h8000_0001 : 32'hFFFF_FFFE]     :/ 5
        };

        mul_op inside {MUL, MULH, MULHSU, MULHU};

        rs1_reg inside {[5'd1:5'd31]};
        rs2_reg inside {[5'd1:5'd31]};
        rd_reg  inside {[5'd0:5'd31]};
        rs1_reg != rs2_reg;
    }

    function new(string name = "instruction_seq_mul");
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
            operand_a_val,
            operand_b_val,
            rs1_reg,
            rs2_reg,
            rd_reg,
            mul_op
        )) begin
            `uvm_fatal(
                "PAYLOAD_RANDOMIZE_FAIL",
                "Failed to randomize MUL payload"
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

    task automatic send_mul_op(
        input instr_e   op_sel,
        input bit [4:0] rd,
        input bit [4:0] rs1,
        input bit [4:0] rs2
    );
        instruction_seq_item item;

        item = instruction_seq_item::type_id::create("mul_item");

        start_item(item);

        if (!item.randomize() with {
            group == MULDIV;
            op == local::op_sel;

            data.r_type.rd  == local::rd;
            data.r_type.rs1 == local::rs1;
            data.r_type.rs2 == local::rs2;
        }) begin
            `uvm_fatal("RANDOMIZE_FAIL", "Failed to randomize MUL op")
        end

        finish_item(item);
        completed_txns++;
    endtask : send_mul_op

    virtual task body();
        bit [31:0] corners[6] = '{
            32'h0000_0000,
            32'h0000_0001,
            32'hFFFF_FFFF,
            32'h8000_0000,
            32'h7FFF_FFFF,
            32'hAAAA_AAAA
        };
        instr_e mul_ops[4] = '{MUL, MULH, MULHSU, MULHU};
        int op_i, i, j;

        completed_txns = 0;

        // Directed sign corner matrix across MUL/MULH/MULHSU/MULHU (4 * 6 * 6 = 144 combinations)
        while (corner_idx < 288 && completed_txns < num_txns) begin
            op_i = (corner_idx % 144) / 36;                         
            i    = (corner_idx % 36) / 6;
            j    = corner_idx % 6;
            corner_idx++;

            load_reg(5'd1, corners[i]);
            load_reg(5'd2, corners[j]);
            send_mul_op(mul_ops[op_i], 5'd3, 5'd1, 5'd2);

            if (mul_ops[op_i] inside {MULH, MULHSU, MULHU} && completed_txns < num_txns) begin
                case (j % 3)                                                                   
                    0: send_mul_op(MUL, 5'd4, 5'd3, 5'd1); 
                    1: send_mul_op(MUL, 5'd4, 5'd1, 5'd3); 
                    2: send_mul_op(MUL, 5'd4, 5'd3, 5'd3); 
                endcase                                                                        
            end          
        end

        // Randomized MUL/MULH/MULHSU/MULHU operations with corner & random operands
        while (completed_txns < num_txns) begin
            randomize_payload();
            load_reg(rs1_reg, operand_a_val);
            load_reg(rs2_reg, operand_b_val);
            send_mul_op(mul_op, rd_reg, rs1_reg, rs2_reg);

            if ((mul_op inside {MULH, MULHSU, MULHU}) && (rd_reg != 5'd0) && (completed_txns < num_txns)) begin 
                case (completed_txns % 3)                                                     
                    0: send_mul_op(MUL, rs1_reg, rd_reg, rs2_reg);
                    1: send_mul_op(MUL, rs1_reg, rs2_reg, rd_reg);
                    2: send_mul_op(MUL, rs1_reg, rd_reg, rd_reg); 
                endcase                                                                        
            end          
        end

        `uvm_info(
            "MUL_SEQ",
            $sformatf(
                "Completed MUL sequence; target=%0d, emitted=%0d instructions",
                num_txns,
                completed_txns
            ),
            UVM_MEDIUM
        )
    endtask : body

endclass : instruction_seq_mul
