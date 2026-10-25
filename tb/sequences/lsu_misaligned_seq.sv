class lsu_misaligned_seq extends uvm_sequence #(instruction_seq_item);
    `uvm_object_utils(lsu_misaligned_seq)

    // Configuration
    int unsigned num_rounds = 100;

    // Counters
    int unsigned completed_lsu_accesses;
    int num_txns;
    int completed_txns;


    function new(string name = "lsu_misaligned_seq");
        super.new(name);
    endfunction : new


    // LUI rd, offset20
    task automatic issue_lui(
        input bit [4:0]  rd,
        input bit [19:0] offset20
    );

        instruction_seq_item item;

        item = instruction_seq_item::type_id::create("item");

        start_item(item);

        if (!item.randomize() with {
            group == UPPER;
            op == LUI;
            force_corner == 0;

            data.raw[31:12] == local::offset20;
            data.raw[11:7]  == local::rd;
            delay == 0;
        }) begin
            `uvm_fatal("MISALIGN_RAND", "Failed to randomize LUI")
        end

        finish_item(item);

    endtask : issue_lui

    // ---------------------------------------------------------
    // Emit ADDI rd, rs1, offset12
    // ---------------------------------------------------------
    task automatic issue_addi(
        input bit [4:0]  rd,
        input bit [4:0]  rs1,
        input bit [11:0] offset12
    );

        instruction_seq_item item;

        item = instruction_seq_item::type_id::create("item");

        start_item(item);

        if (!item.randomize() with {
            group == ALU_I;
            op == ADDI;
            force_corner == 0;

            data.raw[31:20] == local::offset12;
            data.raw[19:15] == local::rs1;
            data.raw[11:7]  == local::rd;
            delay == 0;
        }) begin
            `uvm_fatal("MISALIGN_RAND", "Failed to randomize ADDI")
        end

        finish_item(item);

    endtask : issue_addi

    task automatic issue_constant(
        input bit [4:0]  rd,
        input bit [31:0] value
    );

        bit [31:0] rounded;
        bit [19:0] upper_offset;
        bit [11:0] lower_offset;

        rounded   = value + 32'h0000_0800;
        upper_offset = rounded[31:12];
        lower_offset = value[11:0];

        issue_lui (rd, upper_offset);
        issue_addi(rd, rd, lower_offset);

    endtask : issue_constant

    // address = x5 + offset
    task automatic issue_load(
        input instr_e    load_op,
        input bit [4:0]  rd,
        input bit [11:0] offset
    );

        instruction_seq_item item;

        item = instruction_seq_item::type_id::create("item");

        start_item(item);

        if (!item.randomize() with {
            group == LOAD;
            op == local::load_op;
            force_corner == 0;

            data.raw[31:20] == local::offset;
            data.raw[19:15] == 5'd5;
            data.raw[11:7]  == local::rd;
            delay == 0;
        }) begin
            `uvm_fatal(
                "MISALIGN_RAND",
                $sformatf("Failed to randomize load op=%0d", load_op)
            )
        end

        finish_item(item);

        completed_lsu_accesses++;

    endtask : issue_load

    // address = x5 + offset
    task automatic issue_store(
        input instr_e    store_op,
        input bit [4:0]  rs2,
        input bit [11:0] offset
    );

        instruction_seq_item item;

        item = instruction_seq_item::type_id::create("item");

        start_item(item);

        if (!item.randomize() with {
            group == STORE;
            op == local::store_op;
            force_corner == 0;

            data.raw[31:25] == local::offset[11:5];
            data.raw[24:20] == local::rs2;
            data.raw[19:15] == 5'd5;
            data.raw[11:7]  == local::offset[4:0];
            delay == 0;
        }) begin
            `uvm_fatal(
                "MISALIGN_RAND",
                $sformatf("Failed to randomize store op=%0d", store_op)
            )
        end

        finish_item(item);

        completed_lsu_accesses++;

    endtask : issue_store

    // JAL x0, 0
    task automatic issue_end_loop();

        instruction_seq_item item;

        item = instruction_seq_item::type_id::create("item");

        start_item(item);

        if (!item.randomize() with {
            group == JUMP;
            op == JAL;
            force_corner == 0;

            data.raw[31:12] == 20'd0;
            data.raw[11:7]  == 5'd0;
            delay == 0;
        }) begin
            `uvm_fatal("MISALIGN_RAND", "Failed to randomize final JAL")
        end

        finish_item(item);

    endtask : issue_end_loop


    virtual task body();
        int unsigned round;
        int unsigned offset_index;

        bit [11:0] offset;
        bit [4:0]  src_reg;
        completed_lsu_accesses = 0;
        completed_txns = 0;

        repeat (num_txns) begin
            // x5 = 0x100
            issue_addi(5'd5, 5'd0, 12'h100);

            issue_constant(5'd3, 32'hA1B2_C3D4);
            issue_constant(5'd4, 32'h5566_7788);

            issue_store(SW, 5'd3, 12'd0);
            issue_store(SW, 5'd4, 12'd4);

            //  offsets 1, 2 and 3 are exercised each round.
            for (round = 0; round < num_rounds; round++) begin
                for (offset_index = 1; offset_index <= 3; offset_index++) begin
                    
                    offset = offset_index[11:0];

                    if (((round + offset_index) % 2) == 0)
                        src_reg = 5'd3;
                    else
                        src_reg = 5'd4;

                    issue_store(SW, src_reg, offset);
                    issue_load (LW, 5'd6, offset);


                    issue_store(SH, src_reg, offset);
                    issue_load (LH, 5'd7, offset);

                end
            end
            completed_txns++;
        end

        issue_end_loop();

        `uvm_info(
            "MISALIGN_SEQ",
            $sformatf(
                "Completed %0d batches of %0d rounds; generated %0d LSU instructions",
                completed_txns,
                num_rounds,
                completed_lsu_accesses
            ),
            UVM_LOW
        )
    endtask : body

endclass : lsu_misaligned_seq
