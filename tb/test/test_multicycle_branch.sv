class test_multicycle_branch extends test_base; 
    `uvm_component_utils(test_multicycle_branch) 

    function new(string name = "test_multicycle_branch", uvm_component parent=null); 
        super.new(name, parent); 
    endfunction : new 

    virtual task run_phase(uvm_phase phase); 
        virtual_seq_multicycle_branch vseq_mb; 

        super.run_phase(phase); 

        phase.raise_objection(this); 
        `uvm_info("DEBUG", "wait for reset deassert before starting virtual sequence", UVM_NONE) 
        `uvm_info("DEBUG", "this is the start of the Multicycle Branch test (risc_multicycle_branch_test)", UVM_NONE) 
        
        vseq_mb = virtual_seq_multicycle_branch::type_id::create("vseq_mb"); 
        vseq_mb.start(env.vsqr); 

        `uvm_info("DEBUG", "this is the end of the Multicycle Branch test (risc_multicycle_branch_test)", UVM_NONE) 
        #100 
        `uvm_info("REPORT", $sformatf("REPORT: Project SCB Data (correct: %0d, errors: %0d) | Project SCB RegFile (correct: %0d, errors: %0d) | Project SCB MUL (correct: %0d, errors: %0d) | Dedicated MUL SCB (pass: %0d, fail: %0d)", env.scb.correct, env.scb.error, env.scb.rf_correct, env.scb.rf_error, env.scb.mul_correct, env.scb.mul_error, env.mul_scb.pass_count, env.mul_scb.fail_count), UVM_NONE) 
        phase.drop_objection(this); 

    endtask : run_phase 

endclass : test_multicycle_branch 

class risc_multicycle_branch_test extends test_multicycle_branch; 
    `uvm_component_utils(risc_multicycle_branch_test) 

    function new(string name = "risc_multicycle_branch_test", uvm_component parent=null); 
        super.new(name, parent); 
    endfunction : new 
endclass : risc_multicycle_branch_test 
