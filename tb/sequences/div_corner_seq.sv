class instruction_seq_div_corner extends uvm_sequence#(instruction_seq_item);
    `uvm_object_utils(instruction_seq_div_corner)

    int num_txns;
    int completed_txns;

    static int corner_idx = 0;

    rand bit [31:0] dividend_val;
    rand bit [31:0] divisor_val;
    rand bit [4:0]  rs1_reg;
    rand bit [4:0]  rs2_reg;
    rand bit [4:0]  rd_reg;
    rand instr_e    div_op;

    constraint div_corner_payload_c {
        dividend_val dist {
            32'h0000_0000                   := 20,
            32'h0000_0001                   := 20,
            32'hFFFF_FFFF                   := 20,
            32'h8000_0000                   := 25,
            32'h7FFF_FFFF                   := 20,
            [32'h0000_0002 : 32'h7FFF_FFFE] :/ 5,
            [32'h8000_0001 : 32'hFFFF_FFFE] :/ 5
        };

        divisor_val dist {
            32'h0000_0000 := 30,
            32'h0000_0001 := 20,
            32'hFFFF_FFFF := 30,
            32'h8000_0000 := 15,
            32'h7FFF_FFFF := 15
        };

        div_op inside {DIV, DIVU, REM, REMU};

        rs1_reg inside {[5'd1:5'd31]};
        rs2_reg inside {[5'd1:5'd31]};
        rd_reg  inside {[5'd0:5'd31]};
        rs1_reg != rs2_reg;
    }

    function new(string name = "instruction_seq_div_corner");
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
            dividend_val,
            divisor_val,
            rs1_reg,
            rs2_reg,
            rd_reg,
            div_op
        )) begin
            `uvm_fatal(
                "PAYLOAD_RANDOMIZE_FAIL",
                "Failed to randomize DIV corner payload"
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

        item = instruction_seq_item::type_id::create("div_corner_item");

        start_item(item);

        if (!item.randomize() with {
            group == MULDIV;
            op == local::op_sel;

            data.r_type.rd  == local::rd;
            data.r_type.rs1 == local::rs1;
            data.r_type.rs2 == local::rs2;
        }) begin
            `uvm_fatal("RANDOMIZE_FAIL", "Failed to randomize DIV corner op")
        end

        finish_item(item);
        completed_txns++;
    endtask : send_div_op

    virtual task body();
        bit [31:0] dividends[6] = '{
            32'h8000_0000, // INT_MIN (-2^31)
            32'h0000_0000, // 0
            32'h0000_0001, // +1
            32'hFFFF_FFFF, // -1
            32'h7FFF_FFFF, // INT_MAX
            32'hAAAA_AAAA  // pattern
        };
        bit [31:0] divisors[5] = '{
            32'h0000_0000, // div-by-zero
            32'hFFFF_FFFF, // -1 (overflow when dividend == INT_MIN)
            32'h0000_0001, // +1
            32'h8000_0000, // INT_MIN
            32'h7FFF_FFFF  // INT_MAX
        };
        instr_e div_ops[4] = '{DIV, DIVU, REM, REMU};
        int op_i, dvd_i, dvs_i;

        completed_txns = 0;

        // Exhaustive directed corner matrix: 4 ops x 6 dividends x 5 divisors = 120 combinations
        while (corner_idx < 240 && completed_txns < num_txns) begin 
            op_i  = (corner_idx % 120) / 30;
            dvd_i = (corner_idx % 30) / 5;
            dvs_i = corner_idx % 5;
            corner_idx++;

            load_reg(5'd1, dividends[dvd_i]);
            load_reg(5'd2, divisors[dvs_i]);
            send_div_op(div_ops[op_i], 5'd3, 5'd1, 5'd2);
        end

        // Continue with constrained corner combinations until num_txns is reached
        while (completed_txns < num_txns) begin
            randomize_payload();
            load_reg(rs1_reg, dividend_val);
            load_reg(rs2_reg, divisor_val);
            send_div_op(div_op, rd_reg, rs1_reg, rs2_reg);
        end

        `uvm_info(
            "DIV_CORNER_SEQ",
            $sformatf(
                "Completed DIV corner sequence; target=%0d, emitted=%0d instructions",
                num_txns,
                completed_txns
            ),
            UVM_MEDIUM
        )
    endtask : body

endclass : instruction_seq_div_corner
