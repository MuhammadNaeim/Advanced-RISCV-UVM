class alu_seq_item extends uvm_sequence_item;
  `uvm_object_utils(alu_seq_item)
  bit prediction_valid=1;
  instr_t instr;
  instr_e op;
  logic [4:0] rd; 
  logic [31:0] pc,rs1_val,rs2_val,operand_a,operand_b;
  logic [31:0] result,jump_target,wb_data;
  logic cmp_result,wb_we;
  logic [5:0] wb_waddr;
  function new(string name="alu_seq_item"); super.new(name); endfunction
  virtual function string convert2string();
    return $sformatf("%-6s rd=x%0d pc=0x%08h instr=0x%08h rs1=0x%08h rs2=0x%08h result=0x%08h cmp=%0b target=0x%08h wb=%0b/x%0d/0x%08h",
      op.name(),rd,pc,instr.raw,rs1_val,rs2_val,result,cmp_result,jump_target,wb_we,wb_waddr,wb_data); 
  endfunction
  virtual function void do_copy(uvm_object rhs);
    alu_seq_item t;
    if(!$cast(t,rhs)) `uvm_fatal("ALU_COPY","Incorrect item type")
    super.do_copy(rhs);
    prediction_valid=t.prediction_valid;
    instr=t.instr; op=t.op; rd=t.rd; pc=t.pc; rs1_val=t.rs1_val; rs2_val=t.rs2_val; 
    operand_a=t.operand_a; operand_b=t.operand_b; result=t.result;
    cmp_result=t.cmp_result; jump_target=t.jump_target;
    wb_we=t.wb_we; wb_waddr=t.wb_waddr; wb_data=t.wb_data;
  endfunction
  virtual function bit do_compare(uvm_object rhs, uvm_comparer comparer); 
    alu_seq_item rhs_; 
    bit ok; 
    if(!$cast(rhs_, rhs)) return 0; 
    ok = super.do_compare(rhs, comparer) && 
         (instr.raw === rhs_.instr.raw)  && 
         (pc        === rhs_.pc)         && 
         (op        === rhs_.op)         && 
         (result    === rhs_.result);       
    if (alu_model_pkg::is_branch(op)) begin 
      ok &= (cmp_result  === rhs_.cmp_result)  && 
            (jump_target === rhs_.jump_target) && 
            (wb_we       === 1'b0);               
    end else begin 
      ok &= (wb_we    === rhs_.wb_we)    && 
            (wb_waddr === rhs_.wb_waddr) && 
            (wb_data  === rhs_.wb_data);    
      if (alu_model_pkg::is_jump(op)) 
        ok &= ((jump_target & 32'hFFFF_FFFE) === (rhs_.jump_target & 32'hFFFF_FFFE)); 
    end 
    return ok; 
  endfunction : do_compare 
endclass
