class test_obi_stall_stress extends test_base; 
    `uvm_component_utils(test_obi_stall_stress) 

    function new(string name = "test_obi_stall_stress", uvm_component parent=null); 
        super.new(name, parent); 
    endfunction : new 

    virtual function void build_phase(uvm_phase phase); 
        super.build_phase(phase); 
    endfunction : build_phase 

    virtual task run_phase(uvm_phase phase); 
        virtual_seq_obi_stall_stress vseq_stall; 

        super.run_phase(phase); 

        phase.raise_objection(this); 
        `uvm_info("DEBUG", "wait for reset deassert before starting virtual sequence", UVM_NONE) 

        `uvm_info("DEBUG", "this is the start of the OBI stall stress test (risc_obi_stall_stress_test)", UVM_NONE) 
        
        vseq_stall = virtual_seq_obi_stall_stress::type_id::create("vseq_stall"); 
        vseq_stall.start(env.vsqr); 

        `uvm_info("DEBUG", "this is the end of the OBI stall stress test (risc_obi_stall_stress_test)", UVM_NONE) 
        #100 
        `uvm_info("REPORT", $sformatf("REPORT: Project SCB Data (correct: %0d, errors: %0d) | Project SCB RegFile (correct: %0d, errors: %0d) | Dedicated RegFile SCB (pass: %0d, fail: %0d)", env.scb.correct, env.scb.error, env.scb.rf_correct, env.scb.rf_error, env.rf_scb.pass_count, env.rf_scb.fail_count), UVM_NONE) 
        phase.drop_objection(this); 

    endtask : run_phase 

endclass : test_obi_stall_stress 

class risc_obi_stall_stress_test extends test_obi_stall_stress; 
    `uvm_component_utils(risc_obi_stall_stress_test) 

    function new(string name = "risc_obi_stall_stress_test", uvm_component parent=null); 
        super.new(name, parent); 
    endfunction : new 
endclass : risc_obi_stall_stress_test 
