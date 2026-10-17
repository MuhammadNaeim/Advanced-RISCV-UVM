class test_div_corner extends test_base;
    `uvm_component_utils(test_div_corner)

    function new(string name = "test_div_corner", uvm_component parent=null);
        super.new(name, parent);
    endfunction : new

    virtual task run_phase(uvm_phase phase);
        virtual_seq_div_corner vseq_div_corner;

        super.run_phase(phase);

        phase.raise_objection(this);
        `uvm_info("DEBUG", "wait for reset deassert before starting virtual sequence", UVM_NONE)
        `uvm_info("DEBUG", "this is the start of the DIV corner test (risc_div_corner_test)", UVM_NONE)
        
        // risc_div_corner_test
        vseq_div_corner = virtual_seq_div_corner::type_id::create("vseq_div_corner");
        vseq_div_corner.start(env.vsqr);

        `uvm_info("DEBUG", "this is the end of the DIV corner test (risc_div_corner_test)", UVM_NONE)
        #100
        `uvm_info("REPORT", $sformatf("REPORT: Project SCB Data (correct: %0d, errors: %0d) | Project SCB RegFile (correct: %0d, errors: %0d) | Project SCB DIV Corner (correct: %0d, errors: %0d) | Dedicated MUL/DIV SCB (pass: %0d, fail: %0d)", env.scb.correct, env.scb.error, env.scb.rf_correct, env.scb.rf_error, env.scb.mul_correct, env.scb.mul_error, env.mul_scb.pass_count, env.mul_scb.fail_count), UVM_NONE)
        phase.drop_objection(this);

    endtask : run_phase

endclass : test_div_corner
class risc_div_corner_test extends test_div_corner;
    `uvm_component_utils(risc_div_corner_test)

    function new(string name = "risc_div_corner_test", uvm_component parent=null);
        super.new(name, parent);
    endfunction : new
endclass : risc_div_corner_test
