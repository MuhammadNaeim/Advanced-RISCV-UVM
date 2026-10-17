virtual class test_base extends uvm_test;

	// components
	environment  env;

	// configs
	instruction_agent_config instr_cfg;
	data_agent_config 		 data_cfg;
	reset_agent_config 		 rst_cfg;
	debug_agent_config      dbg_cfg;
	reg_file_agent_config    rf_cfg;
	mul_agent_config         mul_cfg;

	// variables
	virtual instruction_if instr_vif;
	virtual data_if        data_vif;
	virtual reset_if       rst_vif;
	virtual debug_if       dbg_vif;
	virtual reg_file_if    rf_vif;
	virtual alu_mul_if     mul_vif; 

	function new(string name = "test_base", uvm_component parent = null);
		super.new(name, parent);
	endfunction : new

	virtual function void build_phase(uvm_phase phase);
		super.build_phase(phase);
		env = environment::type_id::create("env", this);
		
		// cfg
		instr_cfg = instruction_agent_config::type_id::create("instr_cfg");
		data_cfg  = data_agent_config::type_id::create("data_cfg");
		rst_cfg   = reset_agent_config::type_id::create("rst_cfg");
		dbg_cfg   = debug_agent_config::type_id::create("dbg_cfg");
		rf_cfg    = reg_file_agent_config::type_id::create("rf_cfg");
		mul_cfg   = mul_agent_config::type_id::create("mul_cfg"); 

		// get interfaces
		if (!uvm_config_db#(virtual instruction_if)::get(this, "", "instr_vif", instr_vif))
			`uvm_fatal(get_full_name(), "Error: can't get the instruction interface")

		if (!uvm_config_db#(virtual data_if)::get(this, "", "data_vif", data_vif))
			`uvm_fatal(get_full_name(), "Error: can't get the data interface")

		if (!uvm_config_db#(virtual reset_if)::get(this, "", "rst_vif", rst_vif))
			`uvm_fatal(get_full_name(), "Error: can't get the reset interface")

		if (!uvm_config_db#(virtual debug_if)::get(this, "", "dbg_vif", dbg_vif))
			`uvm_fatal(get_full_name(), "Error: can't get the debug interface")
		
		if (!uvm_config_db#(virtual reg_file_if)::get(this, "", "rf_vif", rf_vif))
			`uvm_fatal(get_full_name(), "Error: can't get the reg_file interface")

		if (!uvm_config_db#(virtual alu_mul_if)::get(this, "", "alu_mul_vif", mul_vif)) 
			`uvm_fatal(get_full_name(), "Error: can't get the ALU_MUL interface \"alu_mul_vif\" (is it set in top.sv?)") 

		instr_cfg.set_vif(instr_vif);
		instr_cfg.set_mode(UVM_ACTIVE);

		data_cfg.set_vif(data_vif);
		data_cfg.set_mode(UVM_ACTIVE);

		rst_cfg.set_vif(rst_vif);
		rst_cfg.set_mode(UVM_ACTIVE);

		dbg_cfg.set_vif(dbg_vif);
		dbg_cfg.set_mode(UVM_ACTIVE);
		rf_cfg.set_vif(rf_vif);
		rf_cfg.set_mode(UVM_PASSIVE);

		mul_cfg.set_vif(mul_vif);      
		mul_cfg.set_mode(UVM_PASSIVE);

		uvm_config_db#(instruction_agent_config)::set(this, "*", "instr_cfg", instr_cfg);
		uvm_config_db#(data_agent_config)::set(this, "*", "data_cfg", data_cfg);
		uvm_config_db#(reset_agent_config)::set(this, "*", "rst_cfg", rst_cfg);
		uvm_config_db#(debug_agent_config)::set(this, "*", "dbg_cfg", dbg_cfg);
		uvm_config_db#(reg_file_agent_config)::set(this, "*", "reg_file_cfg", rf_cfg);
		uvm_config_db#(mul_agent_config)::set(this, "*", "mul_cfg", mul_cfg);

	endfunction : build_phase

endclass : test_base
