class virtual_seq_corner extends virtual_seq_base;
    `uvm_object_utils(virtual_seq_corner)

    function new(string name = "virtual_seq_corner");
        super.new(name);
    endfunction : new

    virtual task body();
        instruction_seq_lsu_corner instr_seq_lsu;
        instruction_seq_div_corner instr_seq_div_c;
        data_seq_random            data_seq_rand;
        reset_seq                  rst_seq;
        int                        txns_remaining;

        `uvm_info(get_type_name(), "virtual_seq_corner: Inside Body", UVM_LOW);

        txns_remaining = no_txn;

        fork
            begin
                rst_seq = reset_seq::type_id::create("rst_seq");
                rst_seq.start(p_sequencer.rst_sqr);
            end
            begin
                forever begin
                    fork
                        fork
                            begin
                                instr_seq_lsu = instruction_seq_lsu_corner::type_id::create("instr_seq_lsu");
                                instr_seq_lsu.num_txns = txns_remaining;
                                instr_seq_lsu.start(p_sequencer.instr_sqr);
                            end
                            begin
                                instr_seq_div_c = instruction_seq_div_corner::type_id::create("instr_seq_div_c");
                                instr_seq_div_c.num_txns = txns_remaining;
                                instr_seq_div_c.start(p_sequencer.instr_sqr);
                            end
                            begin
                                data_seq_rand = data_seq_random::type_id::create("data_seq_rand");
                                data_seq_rand.num_txns = txns_remaining;
                                data_seq_rand.start(p_sequencer.data_sqr);
                            end
                        join
                        begin
                            cfg.wait_rst_start();
                        end
                    join_any

                    disable fork;

                    if (cfg.as_rst.is_on()) begin
                        txns_remaining = txns_remaining - instr_seq_lsu.completed_txns;

                        `uvm_info(get_type_name(), $sformatf("Reset interrupted LSU corner! Completed %0d txns. Remaining: %0d",
                            instr_seq_lsu.completed_txns, txns_remaining), UVM_LOW);

                        if (txns_remaining <= 0) begin
                            `uvm_info(get_type_name(), "Target txns reached despite reset. Exiting.", UVM_LOW);
                            break;
                        end
                        cfg.wait_rst_end();
                        `uvm_info(get_type_name(), "Reset cleared. Resuming remaining LSU corner txns...", UVM_LOW);
                    end else begin
                        `uvm_info(get_type_name(), "All LSU corner transactions completed successfully!", UVM_LOW);
                        break;
                    end
                end
            end
        join_any

        disable fork;
    endtask : body

endclass : virtual_seq_corner
