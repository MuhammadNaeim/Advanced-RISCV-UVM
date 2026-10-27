class test_corner extends test_base;
	`uvm_component_utils(test_corner)

	function new(string name = "test_corner", uvm_component parent=null);
		super.new(name, parent);
	endfunction : new

	virtual task run_phase(uvm_phase phase);
        virtual_seq_corner vseq_corner;

        super.run_phase(phase);

        phase.raise_objection(this);
        `uvm_info("DEBUG", "wait for reset deassert before starting virtual sequence", UVM_NONE)
        `uvm_info("DEBUG", "this is the start of the LSU corner test", UVM_NONE)
        
        // risc_load_store_aligned_test
        vseq_corner = virtual_seq_corner::type_id::create("vseq_corner");
        vseq_corner.start(env.vsqr);

        `uvm_info("DEBUG", "this is the end of the LSU corner test", UVM_NONE)
        phase.drop_objection(this);

    endtask : run_phase

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("REPORT", $sformatf("this is the report: correct: %0d, errors: %0d", env.scb.correct, env.scb.error), UVM_NONE)
    endfunction : report_phase
endclass : test_corner
