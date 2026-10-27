class test_random extends test_base;
	`uvm_component_utils(test_random)

	function new(string name = "test_random", uvm_component parent=null);
		super.new(name, parent);
	endfunction : new

	virtual function void build_phase(uvm_phase phase);
		super.build_phase(phase);
	endfunction : build_phase

	virtual task run_phase(uvm_phase phase);
		virtual_seq_random vseq_random;

		super.run_phase(phase);

		phase.raise_objection(this);
		`uvm_info("DEBUG", "wait for reset deassert before starting virtual sequence", UVM_NONE)

		`uvm_info("DEBUG", "this is the start of the random test", UVM_NONE)
		
		// risc_random_mix_test
		vseq_random = virtual_seq_random::type_id::create("vseq_random");
		vseq_random.start(env.vsqr);

		`uvm_info("DEBUG", "this is the end of the random test", UVM_NONE)
		phase.drop_objection(this);

	endtask : run_phase

	virtual function void report_phase(uvm_phase phase);
		super.report_phase(phase);
		`uvm_info("REPORT", $sformatf("REPORT: Project SCB Data (correct: %0d, errors: %0d) | Project SCB RegFile (correct: %0d, errors: %0d) | Dedicated RegFile SCB (pass: %0d, fail: %0d)", env.scb.correct, env.scb.error, env.scb.rf_correct, env.scb.rf_error, env.rf_scb.pass_count, env.rf_scb.fail_count), UVM_NONE)
	endfunction : report_phase

endclass : test_random
