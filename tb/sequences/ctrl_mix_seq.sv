class instruction_seq_ctrl_mix extends uvm_sequence#(instruction_seq_item); 
    `uvm_object_utils(instruction_seq_ctrl_mix)                             
    int num_txns;                                                           
    int completed_txns;                                                     
    static int scenario_idx = 0;                                            
    rand bit [31:0] operand_a_val;                                          
    rand bit [31:0] operand_b_val;                                          
    rand bit [4:0]  rs1_reg;                                                
    rand bit [4:0]  rs2_reg;                                                
    rand bit [4:0]  rd_reg;                                                 
    rand instr_e    mc_op;                                                  
    rand instr_e    br_op;                                                  
    rand int        br_dist;                                                
    rand bit        has_raw;                                                
    constraint ctrl_mix_c {                                                 
        mc_op inside {MULH, MULHSU, MULHU, DIV, DIVU, REM, REMU};           
        br_op inside {BEQ, BNE, BGE, BGEU};                                 
        br_dist inside {1, 2};                                              
        operand_a_val dist {                                                
            32'h0000_0001                   := 15,                          
            32'h7FFF_FFFF                   := 15,                          
            32'h8000_0000                   := 15,                          
            32'hFFFF_FFFF                   := 15,                          
            [32'h0000_0002 : 32'h7FFF_FFFE] :/ 20,                          
            [32'h8000_0001 : 32'hFFFF_FFFE] :/ 20                           
        };                                                                  
        operand_b_val dist {                                                
            32'h0000_0000                   := 10,                          
            32'h0000_0001                   := 15,                          
            32'h7FFF_FFFF                   := 15,                          
            32'h8000_0000                   := 15,                          
            32'hFFFF_FFFF                   := 15,                          
            [32'h0000_0002 : 32'h7FFF_FFFE] :/ 15,                          
            [32'h8000_0001 : 32'hFFFF_FFFE] :/ 15                           
        };                                                                  
        rs1_reg inside {[5'd1:5'd28]};                                      
        rs2_reg inside {[5'd1:5'd28]};                                      
        rd_reg  inside {[5'd1:5'd28]};                                      
        rs1_reg != rs2_reg;                                                 
        rd_reg  != rs1_reg;                                                 
        rd_reg  != rs2_reg;                                                 
    }                                                                       
    function new(string name = "instruction_seq_ctrl_mix");                 
        super.new(name);                                                    
    endfunction : new                                                       
    function automatic void split_li(                                       
        input  bit [31:0] value,                                            
        output bit [19:0] upper_imm,                                        
        output bit [11:0] lower_imm                                         
    );                                                                      
        bit [31:0] rounded;                                                 
        rounded   = value + 32'h0000_0800;                                  
        upper_imm = rounded[31:12];                                         
        lower_imm = value[11:0];                                            
    endfunction : split_li                                                  
    task automatic send_lui(                                                
        input bit [4:0]  rd,                                                
        input bit [19:0] upper_imm                                          
    );                                                                      
        instruction_seq_item item;                                          
        item = instruction_seq_item::type_id::create("lui_item");           
        start_item(item);                                                   
        if (!item.randomize() with {                                        
            group == UPPER;                                                 
            op == LUI;                                                      
            data.raw[11:7]  == local::rd;                                   
            data.raw[31:12] == local::upper_imm;                            
        }) begin                                                            
            `uvm_fatal("RANDOMIZE_FAIL", "Failed to randomize LUI")         
        end                                                                 
        finish_item(item);                                                  
        completed_txns++;                                                   
    endtask : send_lui                                                      
    task automatic send_addi(                                               
        input bit [4:0]  rd,                                                
        input bit [4:0]  rs1,                                               
        input bit [11:0] lower_imm                                          
    );                                                                      
        instruction_seq_item item;                                          
        item = instruction_seq_item::type_id::create("addi_item");          
        start_item(item);                                                   
        if (!item.randomize() with {                                        
            group == ALU_I;                                                 
            op == ADDI;                                                     
            data.i_type.rd       == local::rd;                              
            data.i_type.rs1      == local::rs1;                             
            data.i_type.imm_11_0 == local::lower_imm;                       
        }) begin                                                            
            `uvm_fatal("RANDOMIZE_FAIL", "Failed to randomize ADDI")        
        end                                                                 
        finish_item(item);                                                  
        completed_txns++;                                                   
    endtask : send_addi                                                     
    task automatic send_nop();                                              
        send_addi(5'd0, 5'd0, 12'h000);                                     
    endtask : send_nop                                                      
    task automatic load_reg(                                                
        input bit [4:0]  reg_idx,                                           
        input bit [31:0] val                                                
    );                                                                      
        bit [19:0] upper_imm;                                               
        bit [11:0] lower_imm;                                               
        if (reg_idx == 5'd0) return;                                        
        split_li(val, upper_imm, lower_imm);                                
        send_lui(reg_idx, upper_imm);                                       
        send_addi(reg_idx, reg_idx, lower_imm);                             
    endtask : load_reg                                                      
    task automatic send_mc_op(                                              
        input instr_e   op_sel,                                             
        input bit [4:0] rd,                                                 
        input bit [4:0] rs1,                                                
        input bit [4:0] rs2                                                 
    );                                                                      
        instruction_seq_item item;                                          
        item = instruction_seq_item::type_id::create("mc_item");            
        start_item(item);                                                   
        if (!item.randomize() with {                                        
            group == MULDIV;                                                
            op == local::op_sel;                                            
            data.r_type.rd  == local::rd;                                   
            data.r_type.rs1 == local::rs1;                                  
            data.r_type.rs2 == local::rs2;                                  
        }) begin                                                            
            `uvm_fatal("RANDOMIZE_FAIL", "Failed to randomize MC op")       
        end                                                                 
        finish_item(item);                                                  
        completed_txns++;                                                   
    endtask : send_mc_op                                                    
    task automatic send_taken_branch(                                       
        input instr_e   b_op,                                               
        input bit [4:0] rs1,                                                
        input bit [4:0] rs2                                                 
    );                                                                      
        instruction_seq_item item;                                          
        item = instruction_seq_item::type_id::create("br_item");            
        start_item(item);                                                   
        if (!item.randomize() with {                                        
            group == BRANCH;                                                
            op == local::b_op;                                              
            data.b_type.rs1    == local::rs1;                               
            data.b_type.rs2    == local::rs2;                               
            // Offset = +16 bytes (word-aligned, non-zero)                  
            data.b_type.imm_12   == 1'b0;                                   
            data.b_type.imm_11   == 1'b0;                                   
            data.b_type.imm_10_5 == 6'd0;                                   
            data.b_type.imm_4_1  == 4'd8;                                   
        }) begin                                                            
            `uvm_fatal("RANDOMIZE_FAIL", "Failed to randomize taken branch")
        end                                                                 
        finish_item(item);                                                  
        completed_txns++;                                                   
    endtask : send_taken_branch                                             
    virtual task body();                                                    
        instr_e mc_ops[7] = '{MULH, MULHSU, MULHU, DIV, DIVU, REM, REMU};   
        instr_e eq_br_ops[3] = '{BEQ, BGE, BGEU};                           
        int op_i, dist_sel;                                                 
        bit raw_sel;                                                        
        bit [4:0] br_r;                                                     
        completed_txns = 0;                                                 
        while (scenario_idx < 28 && completed_txns < num_txns) begin        
            op_i     = scenario_idx / 4;                                    
            dist_sel = ((scenario_idx / 2) % 2) + 1;                        
            raw_sel  = scenario_idx % 2;                                    
            scenario_idx++;                                                 
            if (!this.randomize()) begin                                    
                `uvm_fatal("RAND_FAIL", "Failed to randomize ctrl_mix")     
            end                                                             
            load_reg(rs1_reg, operand_a_val);                               
            load_reg(rs2_reg, operand_b_val);                               
            send_mc_op(mc_ops[op_i], rd_reg, rs1_reg, rs2_reg);             
            if (dist_sel == 2) begin                                        
                send_nop();                                                 
            end                                                             

            br_r = raw_sel ? rd_reg : rs1_reg;                              
            send_taken_branch(eq_br_ops[scenario_idx % 3], br_r, br_r);     
            send_nop();                                                     
            send_nop();                                                     
            send_nop();                                                     
        end                                                                 
        while (completed_txns < num_txns) begin                             
            if (!this.randomize()) begin                                    
                `uvm_fatal("RAND_FAIL", "Failed to randomize ctrl_mix")     
            end                                                             
            load_reg(rs1_reg, operand_a_val);                               
            load_reg(rs2_reg, operand_b_val);                               
            send_mc_op(mc_op, rd_reg, rs1_reg, rs2_reg);                    
            if (br_dist == 2 && completed_txns < num_txns) begin            
                send_nop();                                                 
            end                                                             
            if (completed_txns < num_txns) begin                            
                br_r = has_raw ? rd_reg : rs1_reg;                          
                send_taken_branch(BEQ, br_r, br_r);                         
            end                                                             
            if (completed_txns < num_txns) send_nop();                      
            if (completed_txns < num_txns) send_nop();                      
            if (completed_txns < num_txns) send_nop();                      
        end                                                                 
        `uvm_info("CTRL_MIX_SEQ", $sformatf("Completed CTRL_MIX sequence; target=%0d, emitted=%0d instructions", num_txns, completed_txns), UVM_MEDIUM) 
    endtask : body                                                          

endclass : instruction_seq_ctrl_mix                                         
