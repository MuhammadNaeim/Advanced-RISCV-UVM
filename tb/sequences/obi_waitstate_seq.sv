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


class data_seq_obi_waitstate extends uvm_sequence#(data_seq_item);
    `uvm_object_utils(data_seq_obi_waitstate)
    `uvm_declare_p_sequencer(data_sequencer)

    bit [31:0] mem [bit [31:0]];
    int num_txns;
    int completed_txns;

    function new(string name = "data_seq_obi_waitstate");
        super.new(name);
    endfunction : new

    virtual task body();
        data_seq_item req_item;
        data_seq_item rsp_item;
        completed_txns = 0;

        repeat(num_txns) begin
            p_sequencer.data_req_fifo.get(req_item);

            rsp_item = data_seq_item::type_id::create("rsp_item");
            rsp_item.addr  = req_item.addr;
            rsp_item.we    = req_item.we;
            rsp_item.be    = req_item.be;
            rsp_item.wdata = req_item.wdata;

            if (req_item.we) begin
                logic [31:0] current_val = mem.exists(req_item.addr) ? mem[req_item.addr] : 32'h0;
                mem[req_item.addr] = apply_be_mask(current_val, req_item.wdata, req_item.be);
                rsp_item.rdata = 32'h0;
                `uvm_info("REACTIVE_SEQ",
                    $sformatf("STORE @ Addr: 0x%0h = 0x%0h (BE: 4'b%04b)", req_item.addr, mem[req_item.addr], req_item.be),
                    UVM_NONE)
            end else begin
                rsp_item.rdata = mem.exists(req_item.addr) ? mem[req_item.addr] : 32'h0;
                `uvm_info("REACTIVE_SEQ",
                    $sformatf("LOAD @ Addr: 0x%0h = 0x%0h", req_item.addr, rsp_item.rdata),
                    UVM_NONE)
            end

            start_item(rsp_item);
                if (!rsp_item.randomize() with {
                    delay dist {
                        0     := 15,
                        [1:2] := 45,
                        [3:5] := 40
                    };
                }) begin
                    `uvm_error("REACTIVE_SEQ", "Randomization failed in data_seq_obi_waitstate!")
                end
            finish_item(rsp_item);

            completed_txns++;
        end
    endtask : body

endclass : data_seq_obi_waitstate
