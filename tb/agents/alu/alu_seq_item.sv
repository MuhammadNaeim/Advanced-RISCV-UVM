class alu_seq_item extends uvm_sequence_item;
  `uvm_object_utils(alu_seq_item)
  bit prediction_valid=1;
  instr_t instr;
  instr_e op;
  logic [31:0] pc,rs1_val,rs2_val,operand_a,operand_b;
  logic [31:0] result,jump_target,wb_data;
  logic cmp_result,wb_we;
  logic [5:0] wb_waddr;
  function new(string name="alu_seq_item"); super.new(name); endfunction
  virtual function string convert2string();
    return $sformatf("%s pc=%h instr=%h rs1=%h rs2=%h result=%h cmp=%b target=%h wb=%b/x%0d/%h",
      op.name(),pc,instr.raw,rs1_val,rs2_val,result,cmp_result,jump_target,wb_we,wb_waddr,wb_data);
  endfunction
  virtual function void do_copy(uvm_object rhs);
    alu_seq_item t;
    if(!$cast(t,rhs)) `uvm_fatal("ALU_COPY","Incorrect item type")
    super.do_copy(rhs);
    prediction_valid=t.prediction_valid;
    instr=t.instr; op=t.op; pc=t.pc; rs1_val=t.rs1_val; rs2_val=t.rs2_val;
    operand_a=t.operand_a; operand_b=t.operand_b; result=t.result;
    cmp_result=t.cmp_result; jump_target=t.jump_target;
    wb_we=t.wb_we; wb_waddr=t.wb_waddr; wb_data=t.wb_data;
  endfunction
endclass
