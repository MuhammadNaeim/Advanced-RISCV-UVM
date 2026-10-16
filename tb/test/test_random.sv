class test_random extends test_base;
	`uvm_component_utils(test_random)


	function new(string name = "test_random", uvm_component parent=null);
		super.new(name, parent);
	endfunction : new

	virtual task run_phase(uvm_phase phase);
		virtual_seq_random vseq_random;

		super.run_phase(phase);

		phase.raise_objection(this);
		`uvm_info("DEBUG", "wait for reset deassert before starting virtual sequence", UVM_NONE)

		`uvm_info("DEBUG", "this is the start of the random test", UVM_NONE)
		
		vseq_random = virtual_seq_random::type_id::create("vseq_random");
		vseq_random.start(env.vsqr);

		`uvm_info("DEBUG", "this is the end of the random test", UVM_NONE)
		#100
		`uvm_info("REPORT", $sformatf("this is the report: correct: %d, errors: %d", env.scb.correct, env.scb.error), UVM_NONE)
		phase.drop_objection(this);

	endtask : run_phase

endclass : test_random
