module alu_bind_wrap(
  input logic clk,rst_n,ex_ready,id_valid,id_active,id_compressed,
  input logic [31:0] id_instr,id_pc,id_rs1,id_rs2,id_target,
  input logic ex_alu_en,ex_alu_ready,
  input logic [31:0] ex_a,ex_b,ex_result,ex_target,ex_wdata,
  input logic ex_cmp,ex_we,
  input logic [5:0] ex_waddr
);
  import shared_pkg::*;
  import alu_model_pkg::*;
  alu_if alu_vif(clk);
  alu_sva checks(alu_vif);
  logic slot_valid,compressed_q;
  logic [31:0] instr_q,pc_q,rs1_q,rs2_q,target_q;
  // Mirror the ID/EX acceptance edge. Bubbles invalidate the metadata even
  // though the DUT keeps alu_en asserted for its dummy ALU_SLTU operation.
  always_ff @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
      slot_valid<=0; compressed_q<=0;
      instr_q<=0; pc_q<=0; rs1_q<=0; rs2_q<=0; target_q<=0;
    end else if(ex_ready) begin
      slot_valid<=id_valid && id_active;
      compressed_q<=id_compressed;
      if(id_valid && id_active) begin
        instr_q<=id_instr; pc_q<=id_pc; rs1_q<=id_rs1; rs2_q<=id_rs2; target_q<=id_target;
      end
    end
  end
  assign alu_vif.rst_n=rst_n;
  assign alu_vif.sample=slot_valid && !compressed_q && ex_alu_en &&
    ex_alu_ready && ex_ready && is_alu_op(decode_instr(instr_q));
  assign alu_vif.instr=instr_q; assign alu_vif.pc=pc_q;
  assign alu_vif.rs1_val=rs1_q; assign alu_vif.rs2_val=rs2_q;
  assign alu_vif.operand_a=ex_a; assign alu_vif.operand_b=ex_b;
  assign alu_vif.result=ex_result; assign alu_vif.cmp_result=ex_cmp;
  // Jumps redirect in ID; conditional branches redirect in EX.
  assign alu_vif.jump_target=is_jump(decode_instr(instr_q)) ? target_q : ex_target;
  assign alu_vif.wb_data=ex_wdata; assign alu_vif.wb_we=ex_we;
  assign alu_vif.wb_waddr=ex_waddr;
`ifndef ALU_NO_UVM
  initial uvm_pkg::uvm_config_db#(virtual alu_if)::set(null,"*","alu_vif",alu_vif);
`endif
endmodule

module alu_bind;
  bind cv32e40p_core alu_bind_wrap alu_bind_i(
    .clk(clk),.rst_n(rst_ni),.ex_ready(ex_ready),.id_valid(id_valid),
    .id_active(instr_valid_id && is_decoding && !id_stage_i.illegal_insn_dec),
    .id_compressed(is_compressed_id),.id_instr(instr_rdata_id),.id_pc(pc_id),
    .id_rs1((instr_rdata_id[6:0]==7'h67) ? id_stage_i.regfile_data_ra_id : id_stage_i.operand_a_fw_id),
    .id_rs2(id_stage_i.operand_b_fw_id),.id_target(jump_target_id),
    .ex_alu_en(alu_en_ex),.ex_alu_ready(ex_stage_i.alu_ready),
    .ex_a(alu_operand_a_ex),.ex_b(alu_operand_b_ex),
    .ex_result(ex_stage_i.alu_result),.ex_cmp(ex_stage_i.alu_cmp_result),
    .ex_target(jump_target_ex),.ex_wdata(regfile_alu_wdata_fw),
    .ex_we(regfile_alu_we_fw),.ex_waddr(regfile_alu_waddr_fw)
  );
endmodule
