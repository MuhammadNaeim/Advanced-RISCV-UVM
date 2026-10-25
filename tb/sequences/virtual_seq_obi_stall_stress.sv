class virtual_seq_obi_stall_stress extends virtual_seq_base; 
    `uvm_object_utils(virtual_seq_obi_stall_stress)          

    function new(string name = "virtual_seq_obi_stall_stress"); 
        super.new(name);                                     
    endfunction : new                                        

    virtual task body();                                     
        instruction_seq_obi_stall_stress instr_seq_stall;    
        data_seq_obi_stall_stress        data_seq_stall;     
        reset_seq                        rst_seq;            
        int                              txns_remaining;     

        `uvm_info(get_type_name(), "virtual_seq_obi_stall_stress: Inside Body", UVM_LOW); 

        txns_remaining = no_txn;                             

        fork                                                 
            begin                                            
                rst_seq = reset_seq::type_id::create("rst_seq"); 
                rst_seq.start(p_sequencer.rst_sqr);          
            end                                              
            begin                                            
                forever begin                                
                    fork                                     
                        fork                                 
                            begin                            
                                instr_seq_stall = instruction_seq_obi_stall_stress::type_id::create("instr_seq_stall"); 
                                instr_seq_stall.num_txns = txns_remaining; 
                                instr_seq_stall.start(p_sequencer.instr_sqr); 
                            end                              
                            begin                            
                                data_seq_stall = data_seq_obi_stall_stress::type_id::create("data_seq_stall"); 
                                data_seq_stall.num_txns = txns_remaining; 
                                data_seq_stall.start(p_sequencer.data_sqr); 
                            end                              
                        join                                 
                        begin                                
                            cfg.wait_rst_start();            
                        end                                  
                    join_any                                 

                    disable fork;                            

                    if (cfg.as_rst.is_on()) begin            
                        txns_remaining = txns_remaining - instr_seq_stall.completed_txns; 

                        `uvm_info(get_type_name(), $sformatf("Reset interrupted OBI stall stress! Completed %0d txns. Remaining: %0d",
                                  instr_seq_stall.completed_txns, txns_remaining), UVM_LOW); 

                        if (txns_remaining <= 0) begin       
                            `uvm_info(get_type_name(), "Target txns reached despite reset. Exiting.", UVM_LOW); 
                            break;                           
                        end                                  
                        cfg.wait_rst_end();                  
                        `uvm_info(get_type_name(), "Reset cleared. Resuming remaining OBI stall stress txns...", UVM_LOW); 
                    end else begin                           
                        `uvm_info(get_type_name(), "All OBI stall stress transactions completed successfully!", UVM_LOW); 
                        break;                               
                    end                                      
                end                                          
            end                                              
        join_any                                             

        disable fork;                                        
    endtask : body                                           

endclass : virtual_seq_obi_stall_stress                      
