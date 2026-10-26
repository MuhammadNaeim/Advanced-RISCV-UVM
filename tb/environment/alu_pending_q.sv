`uvm_analysis_imp_decl(_alu_exp) 
`uvm_analysis_imp_decl(_alu_act) 
class alu_pending_q; 
    alu_seq_item q[$];          
    int unsigned squashed;      

    function void add(alu_seq_item exp_item); 
        q.push_back(exp_item); 
    endfunction : add 

    function bit take(alu_seq_item act_item, output alu_seq_item exp_item); 
        int idx;                  
        idx = -1;                 
        foreach (q[i]) begin      
            if (idx < 0 && q[i].instr.raw === act_item.instr.raw) 
                idx = i;          
        end 
        if (idx < 0) begin 
            exp_item = alu_seq_item::type_id::create("exp_alu_aligned"); 
            exp_item.instr = act_item.instr;                             
            exp_item.op    = act_item.op;                                
            exp_item.rd    = act_item.instr.r_type.rd;                   
        end else begin 
            for (int k = 0; k < idx; k++) void'(q.pop_front()); 
            squashed += idx;          
            exp_item = q.pop_front(); 
        end 
        exp_item.pc = act_item.pc; 
        if ((idx < 0) || (exp_item.rs1_val !== act_item.rs1_val) || (exp_item.rs2_val !== act_item.rs2_val) ||
            (act_item.op inside {AUIPC, JAL, JALR, BEQ, BNE, BLT, BGE, BLTU, BGEU})) begin 
            exp_item.rs1_val = act_item.rs1_val; 
            exp_item.rs2_val = act_item.rs2_val; 
            exp_item.prediction_valid = alu_model_pkg::predict_alu( 
                act_item.op,          
                act_item.instr.raw,   
                act_item.pc,          
                act_item.rs1_val,     
                act_item.rs2_val,     
                exp_item.result,      
                exp_item.jump_target, 
                exp_item.cmp_result   
            ); 
            exp_item.wb_we    = !alu_model_pkg::is_branch(act_item.op); 
            exp_item.wb_waddr = {1'b0, act_item.instr.r_type.rd};       
            exp_item.wb_data  = exp_item.result;                        
        end 
        return 1;                 
    endfunction : take 

    function void flush(); 
        q.delete(); 
    endfunction : flush 

endclass : alu_pending_q 
