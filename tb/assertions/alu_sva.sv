module alu_sva(alu_if vif);
  import shared_pkg::*;
  import alu_model_pkg::*;
  ap_sample_known: assert property(@(posedge vif.clk)
    disable iff(vif.rst_n!==1'b1) !$isunknown(vif.sample));
  ap_fields_known: assert property(@(posedge vif.clk)
    disable iff(vif.rst_n!==1'b1) vif.sample |->
      !$isunknown({vif.instr,vif.pc,vif.result,vif.wb_we}));
  ap_supported: assert property(@(posedge vif.clk)
    disable iff(vif.rst_n!==1'b1) vif.sample |-> is_alu_op(decode_instr(vif.instr)));
  ap_branch: assert property(@(posedge vif.clk)
    disable iff(vif.rst_n!==1'b1)
    (vif.sample && is_branch(decode_instr(vif.instr))) |->
      (vif.wb_we===1'b0 && !$isunknown({vif.cmp_result,vif.jump_target})));
  ap_writeback: assert property(@(posedge vif.clk)
    disable iff(vif.rst_n!==1'b1)
    (vif.sample && !is_branch(decode_instr(vif.instr))) |->
      (vif.wb_we===1'b1 && !$isunknown({vif.wb_waddr,vif.wb_data})));
endmodule
