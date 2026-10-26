class alu_monitor extends monitor_base#(alu_seq_item);
  `uvm_component_utils(alu_monitor)
  virtual alu_if vif;
  int unsigned num_items;
  function new(string name="alu_monitor",uvm_component parent=null); super.new(name,parent); endfunction
  protected virtual task collect_txn();
    alu_seq_item t;
    @(vif.mon_cb);
    if(vif.mon_cb.rst_n!==1'b1) return;
    if($isunknown(vif.mon_cb.sample)) begin
      `uvm_error("ALU_SAMPLE","Unknown sample qualifier")
      return;
    end
    if(!vif.mon_cb.sample) return;
    t=alu_seq_item::type_id::create("item");
    t.instr.raw=vif.mon_cb.instr; t.op=decode_instr(t.instr.raw);
    t.rd=t.instr.r_type.rd;
    t.pc=vif.mon_cb.pc; t.rs1_val=vif.mon_cb.rs1_val; t.rs2_val=vif.mon_cb.rs2_val;
    t.operand_a=vif.mon_cb.operand_a; t.operand_b=vif.mon_cb.operand_b;
    t.result=vif.mon_cb.result; t.cmp_result=vif.mon_cb.cmp_result;
    t.jump_target=vif.mon_cb.jump_target;
    t.wb_we=vif.mon_cb.wb_we; t.wb_waddr=vif.mon_cb.wb_waddr; t.wb_data=vif.mon_cb.wb_data;
    num_items++; ap.write(t);
  endtask
  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("ALU_MON",$sformatf("Published %0d scalar ALU/control transactions",num_items),UVM_LOW)
  endfunction
endclass
