class instruction_seq_obi_waitstate extends uvm_sequence#(instruction_seq_item);
    `uvm_object_utils(instruction_seq_obi_waitstate)

    int num_txns;
    int completed_txns;

    function new(string name = "instruction_seq_obi_waitstate");
        super.new(name);
    endfunction : new

    virtual task body();
        instruction_seq_item item;
        completed_txns = 0;

        repeat(num_txns) begin
            item = instruction_seq_item::type_id::create("item");
            start_item(item);

            if (!item.randomize() with {
                delay dist {
                    0     := 15,
                    [1:2] := 45,
                    [3:5] := 40
                };
            })
                `uvm_fatal("RANDOMIZE_FAIL", "Failed to randomize item in instruction_seq_obi_waitstate")

            finish_item(item);
            completed_txns++;
        end
    endtask : body

endclass : instruction_seq_obi_waitstate
