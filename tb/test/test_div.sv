class test_div extends test_base;
    `uvm_component_utils(test_div)

    function new(string name = "test_div", uvm_component parent=null);
        super.new(name, parent);
    endfunction : new

    virtual task run_phase(uvm_phase phase);
        virtual_seq_div vseq_div;

        super.run_phase(phase);

        phase.raise_objection(this);
        `uvm_info("DEBUG", "wait for reset deassert before starting virtual sequence", UVM_NONE)
        `uvm_info("DEBUG", "this is the start of the DIV test (risc_div_test)", UVM_NONE)
        
        vseq_div = virtual_seq_div::type_id::create("vseq_div");
        vseq_div.start(env.vsqr);

        `uvm_info("DEBUG", "this is the end of the DIV test (risc_div_test)", UVM_NONE)
        phase.drop_objection(this);

    endtask : run_phase

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("REPORT", $sformatf("REPORT: Project SCB Data (correct: %0d, errors: %0d) | Project SCB RegFile (correct: %0d, errors: %0d) | Project SCB DIV (correct: %0d, errors: %0d) | Dedicated MUL/DIV SCB (pass: %0d, fail: %0d)", env.scb.correct, env.scb.error, env.scb.rf_correct, env.scb.rf_error, env.scb.mul_correct, env.scb.mul_error, env.mul_scb.pass_count, env.mul_scb.fail_count), UVM_NONE)
    endfunction : report_phase

endclass : test_div
class risc_div_test extends test_div;
    `uvm_component_utils(risc_div_test)

    function new(string name = "risc_div_test", uvm_component parent=null);
        super.new(name, parent);
    endfunction : new
endclass : risc_div_test
