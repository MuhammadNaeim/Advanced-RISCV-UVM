class instruction_seq_lsu_corner extends uvm_sequence#(instruction_seq_item);
    `uvm_object_utils(instruction_seq_lsu_corner)

    int num_txns;
    int completed_txns;

    rand bit [31:0] corner_value;
    rand bit [4:0]  corner_src_reg;
    rand bit [4:0]  corner_load_rd;

    constraint corner_payload_c {
        corner_value dist {
            32'h00000000 := 1,
            32'hFFFFFFFF := 1,
            32'h80000000 := 1,
            32'h7FFFFFFF := 1,
            32'hAAAAAAAA := 1,
            32'h55555555 := 1,
            32'h00000001 := 1,
            32'hFFFFFFFE := 1,
            32'h0000000F := 1,
            32'h000000F0 := 1
        };

        corner_src_reg inside {[5'd1:5'd4]};
        corner_load_rd inside {[5'd1:5'd4]};
    }

    function new(string name = "instruction_seq_lsu_corner");
        super.new(name);
    endfunction : new

    function automatic void split_li(
        input  bit [31:0] value,
        output bit [19:0] upper_imm,
        output bit [11:0] lower_imm
    );
        bit [31:0] rounded;

        rounded   = value + 32'h00000800;
        upper_imm = rounded[31:12];
        lower_imm = value[11:0];

    endfunction : split_li

    task automatic randomize_payload();

        if (!this.randomize(
            corner_value,
            corner_src_reg,
            corner_load_rd
        )) begin
            `uvm_fatal(
                "PAYLOAD_RANDOMIZE_FAIL",
                "Failed to randomize LSU corner payload"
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

    task automatic send_store_word(
        input bit [11:0] offset,
        input bit [4:0]  src_reg
    );
        instruction_seq_item item;

        bit [11:0] aligned_offset;
        bit [4:0]  imm_low;
        bit [6:0]  imm_high;

        item = instruction_seq_item::type_id::create("seed_store_item");

        aligned_offset = {offset[11:2], 2'b00};
        imm_low        = aligned_offset[4:0];
        imm_high       = aligned_offset[11:5];

        start_item(item);

        if (!item.randomize() with {
            group == STORE;
            op == SW;

            data.s_type.rs1      == 5'd0;
            data.s_type.rs2      == local::src_reg;
            data.s_type.imm_4_0  == local::imm_low;
            data.s_type.imm_11_5 == local::imm_high;
        }) begin
            `uvm_fatal("RANDOMIZE_FAIL", "Failed to randomize seed SW")
        end

        finish_item(item);
        completed_txns++;

    endtask : send_store_word

    task automatic send_load(
        input instr_e    load_op,
        input bit [11:0] offset,
        input bit [4:0]  rd
    );
        instruction_seq_item item;

        item = instruction_seq_item::type_id::create("matching_load_item");

        start_item(item);

        if (!item.randomize() with {
            group == LOAD;
            op == local::load_op;

            data.i_type.rs1      == 5'd0;
            data.i_type.rd       == local::rd;
            data.i_type.imm_11_0 == local::offset;
        }) begin
            `uvm_fatal("RANDOMIZE_FAIL", "Failed to randomize matching LOAD")
        end

        finish_item(item);
        completed_txns++;

    endtask : send_load

    virtual task body();

        instruction_seq_item item;

        bit [19:0] upper_imm;
        bit [11:0] lower_imm;
        bit [11:0] offset;

        instr_e matching_load_op;

        completed_txns = 0;

        repeat (num_txns) begin

            item = instruction_seq_item::type_id::create("item");
            randomize_payload();

            if (!item.randomize() with {
                group dist {
                    ALU_R  := 1,
                    ALU_I  := 1,
                    SHIFT  := 1,
                    LOAD   := 10,
                    STORE  := 10,
                    BRANCH := 1,
                    JUMP   := 1,
                    MULDIV := 1,
                    UPPER  := 1
                };
                if (group == LOAD) {
                    op dist {
                        LB  := 3,
                        LBU := 3,
                        LH  := 2,
                        LHU := 2,
                        LW  := 1
                    };
                }
                if (group == STORE) {
                    op dist {
                        SB := 3,
                        SH := 2,
                        SW := 1
                    };
                }


                if (group inside {ALU_R, MULDIV}) {
                    data.raw[11:7]  inside {[0:4]};
                    data.raw[19:15] inside {[0:4]};
                    data.raw[24:20] inside {[0:4]};
                }
                if (group inside {ALU_I, SHIFT, LOAD}) {
                    data.raw[11:7]  inside {[0:4]};
                    data.raw[19:15] inside {[0:4]};
                }
                if (group == STORE) {
                    data.s_type.rs1 == 5'd0;
                    data.s_type.rs2 == local::corner_src_reg;
                    {
                        data.s_type.imm_11_5,
                        data.s_type.imm_4_0
                    } inside {[12'd0:12'd19]};

                    if (op == SB) {
                        data.s_type.imm_4_0[1:0] dist {
                            2'd0 := 1,
                            2'd1 := 1,
                            2'd2 := 1,
                            2'd3 := 1
                        };
                    }
                    if (op == SH) {
                        data.s_type.imm_4_0[1:0] dist {
                            2'd0 := 1,
                            2'd1 := 1,
                            2'd2 := 1
                        };
                    }
                    if (op == SW)
                        data.s_type.imm_4_0[1:0] == 2'd0;
                }
                if (group == LOAD) {
                    data.i_type.rs1 == 5'd0;
                    data.i_type.rd inside {[5'd1:5'd4]};

                    data.i_type.imm_11_0 inside {
                        [12'd0:12'd19]
                    };
                    if (op inside {LB, LBU}) {
                        data.i_type.imm_11_0[1:0] dist {
                            2'd0 := 1,
                            2'd1 := 1,
                            2'd2 := 1,
                            2'd3 := 1
                        };
                    }
                    if (op inside {LH, LHU}) {
                        data.i_type.imm_11_0[1:0] dist {
                            2'd0 := 1,
                            2'd1 := 1,
                            2'd2 := 1
                        };
                    }
                    if (op == LW)
                        data.i_type.imm_11_0[1:0] == 2'd0;
                }
                if (group == BRANCH) {
                    data.raw[19:15] inside {[0:4]};
                    data.raw[24:20] inside {[0:4]};
                }
                if (group == JUMP) {
                    data.raw[11:7] inside {[0:4]};

                    if (op == JALR)
                        data.raw[19:15] inside {[0:4]};
                }
                if (group == UPPER)
                    data.raw[11:7] inside {[0:4]};
            }) begin
                `uvm_fatal(
                    "RANDOMIZE_FAIL",
                    $sformatf(
                        "Failed to randomize transaction %0d",
                        completed_txns
                    )
                )
            end
            if (item.group == STORE) begin
                offset = {
                    item.data.s_type.imm_11_5,
                    item.data.s_type.imm_4_0
                };

                split_li(corner_value, upper_imm, lower_imm);
                send_lui(corner_src_reg, upper_imm);

                send_addi(
                    corner_src_reg,
                    corner_src_reg,
                    lower_imm
                );

                start_item(item);
                finish_item(item);
                completed_txns++;

                case (item.op)
                    SB: matching_load_op = LB;
                    SH: matching_load_op = LH;
                    SW: matching_load_op = LW;

                    default:
                        `uvm_fatal(
                            "INVALID_STORE_OP",
                            "Invalid STORE opcode"
                        )
                endcase

                send_load(
                    matching_load_op,
                    offset,
                    corner_load_rd
                );
            end
            else if (item.group == LOAD) begin
                offset = item.data.i_type.imm_11_0;

                split_li(corner_value, upper_imm, lower_imm);
                send_lui(corner_src_reg, upper_imm);

                send_addi(
                    corner_src_reg,
                    corner_src_reg,
                    lower_imm
                );

                send_store_word(offset, corner_src_reg);

                start_item(item);
                finish_item(item);
                completed_txns++;
            end
            else begin
                if (!item.randomize() with {
                    group == local::item.group;
                    op    == local::item.op;

                    if (group inside {ALU_R, MULDIV}) {
                        data.raw[11:7]  inside {[0:4]};
                        data.raw[19:15] inside {[0:4]};
                        data.raw[24:20] inside {[0:4]};
                    }

                    if (group inside {ALU_I, SHIFT}) {
                        data.raw[11:7]  inside {[0:4]};
                        data.raw[19:15] inside {[0:4]};
                    }

                    if (group == BRANCH) {
                        data.raw[19:15] inside {[0:4]};
                        data.raw[24:20] inside {[0:4]};
                    }

                    if (group == JUMP) {
                        data.raw[11:7] inside {[0:4]};

                        if (op == JALR)
                            data.raw[19:15] inside {[0:4]};
                    }

                    if (group == UPPER)
                        data.raw[11:7] inside {[0:4]};
                }) begin
                    `uvm_fatal(
                        "RANDOMIZE_FAIL",
                        "Failed to randomize non-LSU instruction"
                    )
                end

                start_item(item);
                finish_item(item);
                completed_txns++;
            end
        end

        `uvm_info(
            "LSU_CORNER_SEQ",
            $sformatf(
                "Completed %0d randomized selections; emitted %0d instructions",
                num_txns,
                completed_txns
            ),
            UVM_MEDIUM
        )

    endtask : body

endclass : instruction_seq_lsu_corner