class instruction_seq_obi_stall_stress extends uvm_sequence#(instruction_seq_item); 
    `uvm_object_utils(instruction_seq_obi_stall_stress)                             

    int num_txns;                                                                   
    int completed_txns;                                                             

    function new(string name = "instruction_seq_obi_stall_stress");                 
        super.new(name);                                                            
    endfunction : new                                                               

    virtual task body();                                                            
        instruction_seq_item item;                                                  
        completed_txns = 0;                                                         

        repeat(num_txns) begin                                                      
            item = instruction_seq_item::type_id::create("item");                   
            start_item(item);                                                       

            // Disable default [0:5] delay constraint to allow long-stall bursts (up to 12 cycles)
            item.delay_c.constraint_mode(0);                                        

            if (!item.randomize() with {                                            
                // Heavy Load/Store mix to stress 2-outstanding LSU & misaligned pairs alongside IF prefetch
                group dist {                                                        
                    LOAD    := 35,                                                  
                    STORE   := 35,                                                  
                    ALU_I   := 10,                                                  
                    ALU_R   := 10,                                                  
                    MULDIV  := 5,                                                   
                    SHIFT   := 3,                                                   
                    UPPER   := 2                                                    
                };                                                                  
                // Long-stall bursts interleaved with fast windows
                delay dist {                                                        
                    0      := 10,                                                   
                    [1:3]  := 20,                                                   
                    [6:12] := 70                                                    
                };                                                                  
            })                                                                      
                `uvm_fatal("RANDOMIZE_FAIL", "Failed to randomize item in instruction_seq_obi_stall_stress") 

            finish_item(item);                                                      
            completed_txns++;                                                       
        end                                                                         
    endtask : body                                                                  

endclass : instruction_seq_obi_stall_stress                                         

// Reactive data slave sequence with long-stall rvalid latency bursts
class data_seq_obi_stall_stress extends data_seq_random;                            
    `uvm_object_utils(data_seq_obi_stall_stress)                                    

    function new(string name = "data_seq_obi_stall_stress");                        
        super.new(name);                                                            
    endfunction : new                                                               

    virtual task body();                                                            
        data_seq_item req_item;                                                     
        data_seq_item rsp_item;                                                     
        completed_txns = 0;                                                         

        repeat(num_txns) begin                                                      
            p_sequencer.data_req_fifo.get(req_item);                                

            rsp_item = data_seq_item::type_id::create("rsp_item");                  
            rsp_item.addr  = req_item.addr;                                         
            rsp_item.we    = req_item.we;                                           
            rsp_item.be    = req_item.be;                                           
            rsp_item.wdata = req_item.wdata;                                        

            if (req_item.we) begin                                                  
                logic [31:0] current_val = mem.exists(req_item.addr) ? mem[req_item.addr] : 32'h0; 
                mem[req_item.addr] = apply_be_mask(current_val, req_item.wdata, req_item.be);      
                rsp_item.rdata = 32'h0;                                             
                `uvm_info("REACTIVE_SEQ",                                           
                    $sformatf("STORE @ Addr: 0x%0h = 0x%0h (BE: 4'b%04b)", req_item.addr, mem[req_item.addr], req_item.be), 
                    UVM_NONE)                                                       
            end else begin                                                          
                rsp_item.rdata = mem.exists(req_item.addr) ? mem[req_item.addr] : 32'h0; 
                `uvm_info("REACTIVE_SEQ",                                           
                    $sformatf("LOAD @ Addr: 0x%0h = 0x%0h", req_item.addr, rsp_item.rdata), 
                    UVM_NONE)                                                       
            end                                                                     

            start_item(rsp_item);                                                   
            rsp_item.delay_c.constraint_mode(0);                                    
            if (!rsp_item.randomize() with {                                        
                delay dist {                                                        
                    0      := 10,                                                   
                    [1:3]  := 20,                                                   
                    [6:12] := 70                                                    
                };                                                                  
            }) begin                                                                
                `uvm_error("REACTIVE_SEQ", "Randomization failed in data_seq_obi_stall_stress!") 
            end                                                                     
            finish_item(rsp_item);                                                  

            completed_txns++;                                                       
        end                                                                         
    endtask : body                                                                  

endclass : data_seq_obi_stall_stress                                                
