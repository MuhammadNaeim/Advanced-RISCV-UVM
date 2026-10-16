package alu_model_pkg;
  import shared_pkg::*;
  function automatic bit is_alu_op(instr_e op);
    return op inside {ADD,SUB,SLT,SLTU,XOR,OR,AND,SLL,SRL,SRA,
      ADDI,SLTI,SLTIU,XORI,ORI,ANDI,SLLI,SRLI,SRAI,
      BEQ,BNE,BLT,BGE,BLTU,BGEU,JAL,JALR,LUI,AUIPC};
  endfunction
  function automatic bit is_branch(instr_e op);
    return op inside {BEQ,BNE,BLT,BGE,BLTU,BGEU};
  endfunction
  function automatic bit is_jump(instr_e op);
    return op inside {JAL,JALR};
  endfunction
  function automatic bit predict_alu(instr_e op,logic [31:0] instr,pc,rs1,rs2,
      output logic [31:0] result,target,output logic cmp);
    logic [31:0] immediate,b;
    result=0; target=0; cmp=0;
    if(!is_alu_op(op) || $isunknown(instr) || $isunknown(pc)) return 0;
    if(!(op inside {LUI,AUIPC,JAL}) && $isunknown(rs1)) return 0;
    if((op inside {ADD,SUB,SLT,SLTU,XOR,OR,AND,SLL,SRL,SRA,BEQ,BNE,BLT,BGE,BLTU,BGEU}) && $isunknown(rs2)) return 0;
    immediate={{20{instr[31]}},instr[31:20]};
    b=(instr[6:0]==7'h13) ? immediate : rs2;
    case(op)
      ADD,ADDI: result=rs1+b;
      SUB: result=rs1-rs2;
      AND,ANDI: result=rs1&b;
      OR,ORI: result=rs1|b;
      XOR,XORI: result=rs1^b;
      SLT,SLTI: result={31'b0,($signed(rs1)<$signed(b))};
      SLTU,SLTIU: result={31'b0,(rs1<b)};
      SLL,SLLI: result=rs1 << b[4:0];
      SRL,SRLI: result=rs1 >> b[4:0];
      SRA,SRAI: result=$signed(rs1) >>> b[4:0];
      LUI: result={instr[31:12],12'b0};
      AUIPC: result=pc+{instr[31:12],12'b0};
      JAL: begin
        result=pc+4;
        target=pc+{{11{instr[31]}},instr[31],instr[19:12],instr[20],instr[30:21],1'b0};
      end
      JALR: begin result=pc+4; target=(rs1+immediate)&32'hffff_fffe; end
      BEQ: cmp=rs1==rs2;
      BNE: cmp=rs1!=rs2;
      BLT: cmp=$signed(rs1)<$signed(rs2);
      BGE: cmp=$signed(rs1)>=$signed(rs2);
      BLTU: cmp=rs1<rs2;
      BGEU: cmp=rs1>=rs2;
      default: return 0;
    endcase
    if(is_branch(op)) begin
      result={32{cmp}};
      target=pc+{{19{instr[31]}},instr[31],instr[7],instr[30:25],instr[11:8],1'b0};
    end
    return 1;
  endfunction
endpackage
