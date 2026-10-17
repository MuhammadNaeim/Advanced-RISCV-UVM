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
        return 1;                 
    endfunction : take 

    function void flush(); 
        q.delete(); 
    endfunction : flush 

endclass : mul_pending_q 
