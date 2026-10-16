class alu_agent_config extends agent_config_base;
  `uvm_object_utils(alu_agent_config)
  local virtual alu_if vif;
  function new(string name="alu_agent_config"); super.new(name); mode=UVM_PASSIVE; endfunction
  virtual function void set_vif(virtual alu_if value);
    if(vif!=null) `uvm_fatal("ALU_CONFIG","Interface already configured")
    vif=value;
  endfunction
  virtual function virtual alu_if get_vif(); return vif; endfunction
endclass
