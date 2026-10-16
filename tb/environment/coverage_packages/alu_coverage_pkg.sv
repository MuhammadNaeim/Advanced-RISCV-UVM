package alu_coverage_pkg;
  import shared_pkg::*;
  covergroup alu_covgp with function sample(instr_e op,logic [31:0] a,b,
      logic [31:0] result,logic cmp,logic [4:0] rd);
    option.per_instance=1;
    cp_op: coverpoint op {
      bins operations[]={ADD,SUB,SLT,SLTU,XOR,OR,AND,SLL,SRL,SRA,
        ADDI,SLTI,SLTIU,XORI,ORI,ANDI,SLLI,SRLI,SRAI,
        BEQ,BNE,BLT,BGE,BLTU,BGEU,JAL,JALR,LUI,AUIPC};
    }
    cp_sign: coverpoint {a[31],b[31]} { bins signs[]={[0:3]}; }
    cp_a: coverpoint a { bins zero={0}; bins minus_one={32'hffff_ffff};
      bins min_signed={32'h8000_0000}; bins max_signed={32'h7fff_ffff}; bins other=default; }
    cp_b: coverpoint b { bins zero={0}; bins minus_one={32'hffff_ffff};
      bins min_signed={32'h8000_0000}; bins max_signed={32'h7fff_ffff}; bins other=default; }
    cp_shift: coverpoint b[4:0] iff(op inside {SLL,SRL,SRA,SLLI,SRLI,SRAI}) {
      bins counts[]={[0:31]}; }
    cp_branch: coverpoint cmp iff(op inside {BEQ,BNE,BLT,BGE,BLTU,BGEU});
    cp_result_zero: coverpoint (result==0);
    cp_rd: coverpoint rd iff(!(op inside {BEQ,BNE,BLT,BGE,BLTU,BGEU})) { bins registers[]={[0:31]}; }
    op_sign: cross cp_op,cp_sign;
  endgroup
endpackage
