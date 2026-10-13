class alu_agent extends agent_base#(alu_seq_item);
  `uvm_component_utils(alu_agent)
  alu_agent_config cfg;
  alu_monitor mon;
  function new(string name="alu_agent",uvm_component parent=null); super.new(name,parent); endfunction
  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if(!uvm_config_db#(alu_agent_config)::get(this,"","alu_cfg",cfg))
      `uvm_fatal("ALU_CONFIG","Missing alu_cfg")
    super.cfg=cfg;
    if(cfg.get_mode()!=UVM_PASSIVE) `uvm_fatal("ALU_MODE","ALU agent is passive")
    mon=alu_monitor::type_id::create("mon",this);
  endfunction
  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    mon.vif=cfg.get_vif(); mon.set_cfg(cfg); mon.ap.connect(mon_ap);
  endfunction
  virtual function void start_of_simulation_phase(uvm_phase phase);
    super.start_of_simulation_phase(phase);
    if(cfg.get_vif()==null) `uvm_fatal("ALU_CONFIG","Null ALU virtual interface")
  endfunction
endclass
