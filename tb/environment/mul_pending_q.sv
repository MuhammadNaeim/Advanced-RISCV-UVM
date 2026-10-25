`uvm_analysis_imp_decl(_mul_exp)
`uvm_analysis_imp_decl(_mul_act)
class mul_pending_q; 
    mul_seq_item q[$];          
    int unsigned squashed;      

    function void add(mul_seq_item exp_item); 
        q.push_back(exp_item); 
    endfunction : add 

    function bit take(mul_seq_item act_item, output mul_seq_item exp_item); 
        int idx;                  
        idx = -1;                 
        foreach (q[i]) begin      
            if (idx < 0 && q[i].instr.raw === act_item.instr.raw) 
                idx = i;         
        end 
        if (idx < 0) return 0;    
        for (int k = 0; k < idx; k++) void'(q.pop_front()); 
        squashed += idx;          
        exp_item = q.pop_front(); 
        exp_item.pc = act_item.pc; 
        if ((exp_item.rs1_val !== act_item.rs1_val) || (exp_item.rs2_val !== act_item.rs2_val)) begin
            exp_item.rs1_val = act_item.rs1_val;
            exp_item.rs2_val = act_item.rs2_val;
            exp_item.result  = compute_golden(act_item.op, act_item.rs1_val, act_item.rs2_val);
        end
        return 1;                 
    endfunction : take 

    function logic [31:0] compute_golden(instr_e op, logic [31:0] a, logic [31:0] b);
        logic [63:0] p;
        case (op)
            MUL   : begin p = longint'($signed(a)) * longint'($signed(b)); return p[31:0];  end
            MULH  : begin p = longint'($signed(a)) * longint'($signed(b)); return p[63:32]; end
            MULHSU: begin p = longint'($signed(a)) * longint'({32'b0, b}); return p[63:32]; end
            MULHU : begin p = {32'b0, a} * {32'b0, b};                     return p[63:32]; end
            DIV   : begin
                if (b == 32'b0)                               return 32'hFFFF_FFFF;
                if (a == 32'h8000_0000 && b == 32'hFFFF_FFFF) return 32'h8000_0000;
                return $signed(a) / $signed(b);
            end
            DIVU  : return (b == 32'b0) ? 32'hFFFF_FFFF : (a / b);
            REM   : begin
                if (b == 32'b0)                               return a;
                if (a == 32'h8000_0000 && b == 32'hFFFF_FFFF) return 32'b0;
                return $signed(a) % $signed(b);
            end
            REMU  : return (b == 32'b0) ? a : (a % b);
            default: return 32'bx;
        endcase
    endfunction : compute_golden

    function void flush(); 
        q.delete(); 
    endfunction : flush 

endclass : mul_pending_q 
