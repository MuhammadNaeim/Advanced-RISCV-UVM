class environment extends uvm_env;
	`uvm_component_utils(environment)

	// components
	coverage_collector  cov;
	predictor           pdt;
	scoreboard		    scb;

    // agents
	instruction_agent   instr_agt;
	data_agent           data_agt;
	reset_agent           rst_agt;
	debug_agent           dbg_agt;
	reg_file_agent         rf_agt;
	mul_agent             mul_agt;
	alu_agent             alu_agt;

	mul_scoreboard      mul_scb;
	reg_file_scoreboard  rf_scb;
    alu_scoreboard      alu_scb;

    alu_agent_config alu_cfg;
    virtual alu_if alu_vif;

    // virtual sequencer
	virtual_sequencer vsqr;

	function new(string name = "environment", uvm_component parent=null);
		super.new(name, parent);
	endfunction : new

	virtual function void build_phase(uvm_phase phase);
		super.build_phase(phase);

		cov    = coverage_collector::type_id::create("cov", this);
		pdt    = predictor::type_id::create("pdt", this);
		scb    = scoreboard::type_id::create("scb", this);

		instr_agt = instruction_agent::type_id::create("instr_agt", this);
		data_agt  = data_agent::type_id::create("data_agt", this);
		rst_agt   = reset_agent::type_id::create("rst_agt", this);
		dbg_agt   = debug_agent::type_id::create("dbg_agt", this);
		rf_agt    = reg_file_agent::type_id::create("rf_agt", this);
		mul_agt = mul_agent::type_id::create("mul_agt", this);

		rf_scb  = reg_file_scoreboard::type_id::create("rf_scb", this);
		mul_scb = mul_scoreboard::type_id::create("mul_scb", this);

        if(!uvm_config_db#(virtual alu_if)::get(this,"","alu_vif",alu_vif))
            `uvm_fatal("ALU_VIF","Missing alu_vif: compile and instantiate alu_bind")
        alu_cfg=alu_agent_config::type_id::create("alu_cfg");
        alu_cfg.set_vif(alu_vif); alu_cfg.set_mode(UVM_PASSIVE);
        uvm_config_db#(alu_agent_config)::set(this,"alu_agt","alu_cfg",alu_cfg);
        alu_agt=alu_agent::type_id::create("alu_agt",this);
        alu_scb=alu_scoreboard::type_id::create("alu_scb",this);

		vsqr = virtual_sequencer::type_id::create("vsqr", this);
	endfunction : build_phase

	virtual function void connect_phase(uvm_phase phase);
		super.connect_phase(phase);
		// cov
		instr_agt.mon_ap.connect(cov.instr_exp);
		data_agt.mon_ap.connect(cov.data_exp);
		rf_agt.mon_ap.connect(cov.rf_exp);
		mul_agt.mon_ap.connect(cov.mul_exp);
        alu_agt.mon_ap.connect(cov.alu_exp);

		// pdt
		instr_agt.mon_ap.connect(pdt.instr_imp);

		// scb
		data_agt.mon_ap.connect(scb.data_act_exp);
		pdt.data_ap.connect(scb.data_exp_exp);
		rf_agt.mon_ap.connect(scb.rf_act_exp);
		pdt.rf_ap.connect(scb.rf_exp_exp);
		pdt.mul_ap.connect(scb.mul_exp_imp);
		mul_agt.mon_ap.connect(scb.mul_act_imp);
		pdt.alu_ap.connect(scb.alu_exp_imp);     
		alu_agt.mon_ap.connect(scb.alu_act_imp); 

		// mini_scb
		rf_agt.mon_ap.connect(rf_scb.analysis_export);
		pdt.mul_ap.connect(mul_scb.mul_exp_imp);
		mul_agt.mon_ap.connect(mul_scb.mul_act_imp);
		pdt.alu_ap.connect(alu_scb.alu_exp_imp);     
		alu_agt.mon_ap.connect(alu_scb.alu_act_imp); 

		// rst
		rst_agt.rst_ap.connect(cov.rst_imp);
		rst_agt.rst_ap.connect(pdt.rst_imp);
		rst_agt.rst_ap.connect(scb.rst_imp);
		rst_agt.rst_ap.connect(rf_scb.rst_imp);

        pdt.alu_ap.connect(alu_scb.alu_exp_exp);
        alu_agt.mon_ap.connect(alu_scb.alu_act_exp);
        rst_agt.rst_ap.connect(alu_scb.rst_imp);
		rst_agt.rst_ap.connect(alu_scb.rst_imp); 
		rst_agt.rst_ap.connect(mul_scb.rst_imp);
		


		// connect virtual sequencer to agent sequencers
		vsqr.instr_sqr = instr_agt.sqr;
		vsqr.data_sqr  = data_agt.sqr;
		vsqr.rst_sqr   = rst_agt.rst_sqr;

			//connect alu mon
		alu_agt.mon_ap.connect(pdt.alu_imp);
	endfunction : connect_phase

endclass : environment
