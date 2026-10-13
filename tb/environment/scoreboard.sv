class scoreboard extends uvm_scoreboard;
    `uvm_component_utils(scoreboard)

    // data exports
    uvm_analysis_export #(data_seq_item) data_act_exp;
    uvm_analysis_export #(data_seq_item) data_exp_exp;

    // data fifos
    uvm_tlm_analysis_fifo #(data_seq_item) data_act_fifo;
    uvm_tlm_analysis_fifo #(data_seq_item) data_exp_fifo;

    // reset imp
    uvm_analysis_imp_rst #(reset_item, scoreboard) rst_imp;

    // vars
    int correct, error;

    // Add a UVM event to synchronize the reset
    uvm_event rst_event;

    uvm_analysis_export   #(mul_seq_item) mul_act_exp;   
    uvm_analysis_export   #(mul_seq_item) mul_exp_exp;   
    uvm_tlm_analysis_fifo #(mul_seq_item) mul_act_fifo;  
    uvm_tlm_analysis_fifo #(mul_seq_item) mul_exp_fifo;  
    int mul_correct, mul_error;  

    function new(string name = "scoreboard", uvm_component parent=null);
        super.new(name, parent);
    endfunction : new

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        data_act_exp = new("data_act_exp", this);
        data_exp_exp = new("data_exp_exp", this);

        data_act_fifo = new("data_act_fifo", this);
        data_exp_fifo = new("data_exp_fifo", this);

        rst_imp   = new("rst_imp", this);
        rst_event = new("rst_event");

        mul_act_exp  = new("mul_act_exp", this);  
        mul_exp_exp  = new("mul_exp_exp", this);  
        mul_act_fifo = new("mul_act_fifo", this); 
        mul_exp_fifo = new("mul_exp_fifo", this); 
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        data_act_exp.connect(data_act_fifo.analysis_export);
        data_exp_exp.connect(data_exp_fifo.analysis_export);
        mul_act_exp.connect(mul_act_fifo.analysis_export);
        mul_exp_exp.connect(mul_exp_fifo.analysis_export);
    endfunction

    // reset handler
    virtual function void write_rst(reset_item rst_item);
        if (rst_item.reset_state == 1'b0) begin
            data_act_fifo.flush();
            data_exp_fifo.flush();
            rst_event.trigger();
            `uvm_info("SCB_RST", "Scoreboard pipeline FIFOs flushed due to reset", UVM_HIGH)
        end
    endfunction

    // compare
    virtual task run_phase(uvm_phase phase);
        super.run_phase(phase);

        forever begin
            data_seq_item data_act_item, data_exp_item;
            fork
                fork
                    begin
                        // Predictor produces expected item earlier; grab expected first
                        data_exp_fifo.get(data_exp_item);
                        data_act_fifo.get(data_act_item);

                        // Compare
                        if (data_exp_item.compare(data_act_item)) begin
                            correct++;
                            `uvm_info("DATA_SCB_PASS", $sformatf("Match! %0s  vs  %0s", data_act_item.convert2string(), data_exp_item.convert2string()), UVM_FULL)
                        end
                        else begin
                            error++;
                            `uvm_error("DATA_SCB_FAIL", $sformatf("Mismatch on %0s: \nExpected C: %s \nActual C: %s", data_act_item.get_full_name(), data_exp_item.convert2string(), data_act_item.convert2string()))
                        end
                    end

                    begin                                                     
                        mul_seq_item mul_act_item, mul_exp_item;              
                        while (mul_exp_fifo.try_get(mul_exp_item)) begin      
                            mul_act_fifo.get(mul_act_item);                   
                            mul_check(mul_exp_item, mul_act_item);            
                        end                                                   
                    end      
                    // begin

                    // end
                join
                begin
                    rst_event.wait_trigger();
                end
            join_any

            disable fork;
        end
    endtask : run_phase

    // (MUL/DIV integration): one EXPECTED vs one ACTUAL RV32M op.
    protected function void mul_check(mul_seq_item mul_exp_item, mul_seq_item mul_act_item); 
        if (mul_exp_item.compare(mul_act_item)) begin                        
            mul_correct++;                                                   
            `uvm_info("MUL_SCB_PASS", $sformatf("Match! %s", mul_act_item.convert2string()), UVM_FULL) 
        end                                                                  
        else begin                                                           
            mul_error++;                                                     
            `uvm_error("MUL_SCB_FAIL", $sformatf("Mismatch: op=%s rd=x%0d rs1=0x%08h rs2=0x%08h expected=0x%08h actual=0x%08h\nExpected: %s\nActual  : %s", mul_act_item.op.name(), mul_act_item.rd, mul_act_item.rs1_val, mul_act_item.rs2_val, mul_exp_item.result, mul_act_item.result, mul_exp_item.convert2string(), mul_act_item.convert2string())) 
        end                                                                   
    endfunction : mul_check                                                   


    virtual function void check_phase(uvm_phase phase);                      
        mul_seq_item mul_act_item, mul_exp_item;                             
        super.check_phase(phase);                                            
        while (mul_exp_fifo.try_get(mul_exp_item)) begin                      
            if (!mul_act_fifo.try_get(mul_act_item)) begin                    
                `uvm_error("MUL_SCB_FAIL", $sformatf("EXPECTED with no ACTUAL: %s", mul_exp_item.convert2string())) 
                break;                                                        
            end                                                               
            mul_check(mul_exp_item, mul_act_item);                            
        end                                                                   
        if (!mul_act_fifo.is_empty())                                         
            `uvm_error("MUL_SCB_FAIL", $sformatf("%0d ACTUAL RV32M items with no EXPECTED", mul_act_fifo.used())) 
    endfunction : check_phase                                                

    virtual function void report_phase(uvm_phase phase);                  
        super.report_phase(phase);                                          
        `uvm_info("MUL_SCB", $sformatf("RV32M Checked : %0d   PASS : %0d   FAIL : %0d", mul_correct + mul_error, mul_correct, mul_error), UVM_NONE) 
    endfunction : report_phase

endclass : scoreboard
