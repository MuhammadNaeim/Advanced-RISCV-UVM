interface alu_if(input logic clk);
  logic rst_n,sample;
  logic [31:0] instr,pc,rs1_val,rs2_val;
  logic [31:0] operand_a,operand_b,result,jump_target,wb_data;
  logic cmp_result,wb_we;
  logic [5:0] wb_waddr;
  clocking mon_cb @(posedge clk);
    default input #1step;
    input rst_n,sample,instr,pc,rs1_val,rs2_val;
    input operand_a,operand_b,result,jump_target,cmp_result;
    input wb_data,wb_we,wb_waddr;
  endclocking
endinterface
