class scoreboard extends uvm_scoreboard;
    `uvm_component_utils(scoreboard)

    // data exports
    uvm_analysis_export #(data_seq_item)     data_act_exp;
    uvm_analysis_export #(data_seq_item)     data_exp_exp;

    uvm_analysis_export #(reg_file_seq_item) rf_act_exp;
    uvm_analysis_export #(reg_file_seq_item) rf_exp_exp;


    // data fifos
    uvm_tlm_analysis_fifo #(data_seq_item)     data_act_fifo;
    uvm_tlm_analysis_fifo #(data_seq_item)     data_exp_fifo;

    uvm_tlm_analysis_fifo #(reg_file_seq_item) rf_act_fifo;
    uvm_tlm_analysis_fifo #(reg_file_seq_item) rf_exp_fifo;

    // reset imp
    uvm_analysis_imp_rst #(reset_item, scoreboard) rst_imp;

    uvm_analysis_imp_mul_exp #(mul_seq_item, scoreboard) mul_exp_imp;
    uvm_analysis_imp_mul_act #(mul_seq_item, scoreboard) mul_act_imp;
    mul_pending_q mul_pend;
    int mul_correct, mul_error;

    uvm_analysis_imp_alu_exp #(alu_seq_item, scoreboard) alu_exp_imp;
    uvm_analysis_imp_alu_act #(alu_seq_item, scoreboard) alu_act_imp; 
    alu_pending_q alu_pend;                                           
    int alu_correct, alu_error;     

    // vars
    int correct, error;
    int rf_correct, rf_error;

    // Register File Reference Model (32 integer registers)
    logic [31:0] ref_reg_file [32];

    // Add a UVM event to synchronize the reset
    uvm_event rst_event;

    function new(string name = "scoreboard", uvm_component parent=null);
        super.new(name, parent);
    endfunction : new

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        data_act_exp = new("data_act_exp", this);
        data_exp_exp = new("data_exp_exp", this);
        rf_act_exp   = new("rf_act_exp",   this);
        rf_exp_exp   = new("rf_exp_exp",   this);

        data_act_fifo = new("data_act_fifo", this);
        data_exp_fifo = new("data_exp_fifo", this);
        rf_act_fifo   = new("rf_act_fifo",   this);
        rf_exp_fifo   = new("rf_exp_fifo",   this);

        rst_imp   = new("rst_imp", this);
        rst_event = new("rst_event");

        mul_exp_imp = new("mul_exp_imp", this);
        mul_act_imp = new("mul_act_imp", this);
        mul_pend    = new();

        alu_exp_imp = new("alu_exp_imp", this); 
        alu_act_imp = new("alu_act_imp", this); 
        alu_pend    = new();   
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        data_act_exp.connect(data_act_fifo.analysis_export);
        data_exp_exp.connect(data_exp_fifo.analysis_export);
        rf_act_exp.connect(rf_act_fifo.analysis_export);
        rf_exp_exp.connect(rf_exp_fifo.analysis_export);
    endfunction

    // reset handler
    virtual function void write_rst(reset_item rst_item);
        if (rst_item.reset_state == 1'b0) begin
            data_act_fifo.flush();
            data_exp_fifo.flush();
            rf_act_fifo.flush();
            rf_exp_fifo.flush();
            mul_pend.flush();
            alu_pend.flush(); 
            foreach (ref_reg_file[i]) ref_reg_file[i] = 32'b0;
            rst_event.trigger();
            `uvm_info("SCB_RST", "Scoreboard pipeline FIFOs flushed due to reset", UVM_HIGH)
        end
    endfunction

    // compare
    virtual task run_phase(uvm_phase phase);
        super.run_phase(phase);

        forever begin
            fork
                fork
                    data_check();
                    rf_check();
                join
                begin
                    rst_event.wait_trigger();
                end
            join_any

            disable fork;
        end
    endtask : run_phase

    protected task data_check();
        data_seq_item data_act_item, data_exp_item;
        forever begin
            if (data_exp_fifo.try_get(data_exp_item)) begin
                if (data_act_fifo.try_get(data_act_item)) begin
                    // Compare only when both sides have valid matched transactions.
                    if (data_exp_item.compare(data_act_item)) begin
                        correct++;
                        `uvm_info("DATA_SCB_PASS", $sformatf("Match! %0s  vs  %0s", data_act_item.convert2string(), data_exp_item.convert2string()), UVM_FULL)
                    end else begin
                        error++;
                        `uvm_error("DATA_SCB_FAIL", $sformatf("Mismatch on %0s: \nExpected C: %s \nActual C: %s", data_act_item.get_full_name(), data_exp_item.convert2string(), data_act_item.convert2string()))
                    end
                end else begin
                    `uvm_warning("DATA_SCB_DROP", $sformatf("Dropping stale expected data txn after reset/reorder: %s", data_exp_item.convert2string()))
                end
            end else if (data_act_fifo.try_get(data_act_item)) begin
                `uvm_warning("DATA_SCB_DROP", $sformatf("Dropping stale actual data txn after reset/reorder: %s", data_act_item.convert2string()))
            end else begin
                #1ns;
            end
        end
    endtask : data_check

    protected task rf_check();
        reg_file_seq_item act_item, exp_item;
        forever begin
            if (!rf_act_fifo.try_get(act_item)) begin
                #1ns;
                continue;
            end

            // 1. Check read ports against pre-write reference values
            if (act_item.raddr_a < 32) begin
                if (act_item.rdata_a !== ref_reg_file[act_item.raddr_a]) begin
                    rf_error++;
                    `uvm_error("RF_SCB_FAIL", $sformatf("Mismatch Port A: addr=0x%02h expected=0x%08h got=0x%08h", act_item.raddr_a, ref_reg_file[act_item.raddr_a], act_item.rdata_a))
                end else begin
                    rf_correct++;
                end
            end

            if (act_item.raddr_b < 32) begin
                if (act_item.rdata_b !== ref_reg_file[act_item.raddr_b]) begin
                    rf_error++;
                    `uvm_error("RF_SCB_FAIL", $sformatf("Mismatch Port B: addr=0x%02h expected=0x%08h got=0x%08h", act_item.raddr_b, ref_reg_file[act_item.raddr_b], act_item.rdata_b))
                end else begin
                    rf_correct++;
                end
            end

            if (act_item.raddr_c < 32) begin
                if (act_item.rdata_c !== ref_reg_file[act_item.raddr_c]) begin
                    rf_error++;
                    `uvm_error("RF_SCB_FAIL", $sformatf("Mismatch Port C: addr=0x%02h expected=0x%08h got=0x%08h", act_item.raddr_c, ref_reg_file[act_item.raddr_c], act_item.rdata_c))
                end else begin
                    rf_correct++;
                end
            end

            // 2. Compare actual write with predicted expected write from Predictor, but allow stale writes after reset to be dropped.
            if (act_item.we_a || act_item.we_b) begin
                if (rf_exp_fifo.try_get(exp_item)) begin
                    if (exp_item.we_b && act_item.we_b) begin
                        if ((act_item.waddr_b == exp_item.waddr_b) && (act_item.wdata_b == exp_item.wdata_b)) begin
                            rf_correct++;
                            `uvm_info("RF_SCB_PASS", $sformatf("Predictor Match WB: R[%0d] = 0x%08h", act_item.waddr_b, act_item.wdata_b), UVM_HIGH)
                        end else begin
                            rf_error++;
                            `uvm_error("RF_SCB_FAIL", $sformatf("Predictor Mismatch Port B: Exp R[%0d]=0x%08h, Got R[%0d]=0x%08h",
                                exp_item.waddr_b, exp_item.wdata_b, act_item.waddr_b, act_item.wdata_b))
                        end
                    end else if (exp_item.we_a && act_item.we_a) begin
                        if ((act_item.waddr_a == exp_item.waddr_a) && (act_item.wdata_a == exp_item.wdata_a)) begin
                            rf_correct++;
                            `uvm_info("RF_SCB_PASS", $sformatf("Predictor Match WA: R[%0d] = 0x%08h", act_item.waddr_a, act_item.wdata_a), UVM_HIGH)
                        end else begin
                            rf_error++;
                            `uvm_error("RF_SCB_FAIL", $sformatf("Predictor Mismatch Port A: Exp R[%0d]=0x%08h, Got R[%0d]=0x%08h",
                                exp_item.waddr_a, exp_item.wdata_a, act_item.waddr_a, act_item.wdata_a))
                        end
                    end else begin
                        `uvm_warning("RF_SCB_DROP", $sformatf("Dropping stale predicted RF write after reset/reorder: %s", exp_item.convert2string()))
                    end
                end else begin
                    `uvm_warning("RF_SCB_DROP", $sformatf("Dropping stale actual RF write after reset/reorder: %s", act_item.convert2string()))
                end
            end

            // 3. Update reference model (Port B > Port A priority)
            if (act_item.we_b && (act_item.waddr_b != 0) && (act_item.waddr_b < 32)) begin
                ref_reg_file[act_item.waddr_b] = act_item.wdata_b;
            end
            if (act_item.we_a && (act_item.waddr_a != 0) && (act_item.waddr_a < 32)) begin
                if (!(act_item.we_b && (act_item.waddr_b == act_item.waddr_a))) begin
                    ref_reg_file[act_item.waddr_a] = act_item.wdata_a;
                end
            end
            ref_reg_file[0] = 32'b0;
        end
    endtask : rf_check

    virtual function void write_mul_exp(mul_seq_item item);
        mul_pend.add(item);
    endfunction : write_mul_exp

    virtual function void write_mul_act(mul_seq_item act_item);
        mul_seq_item exp_item;
        if (!mul_pend.take(act_item, exp_item)) begin
            mul_error++;
            `uvm_error("MUL_SCB_FAIL", $sformatf("ACTUAL RV32M op with no EXPECTED (pc=0x%08h instr=0x%08h): %s", act_item.pc, act_item.instr.raw, act_item.convert2string()))
            return;
        end
        mul_check(exp_item, act_item);
    endfunction : write_mul_act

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

    virtual function void write_alu_exp(alu_seq_item item); 
        alu_pend.add(item); 
    endfunction : write_alu_exp 

    virtual function void write_alu_act(alu_seq_item act_item); 
        alu_seq_item exp_item; 
        if (!alu_pend.take(act_item, exp_item)) begin 
            alu_error++; 
            `uvm_error("ALU_SCB_FAIL", $sformatf("ACTUAL ALU/CTRL op with no EXPECTED (pc=0x%08h instr=0x%08h): %s", act_item.pc, act_item.instr.raw, act_item.convert2string())) 
            return; 
        end 
        alu_check(exp_item, act_item); 
    endfunction : write_alu_act 

    protected function void alu_check(alu_seq_item alu_exp_item, alu_seq_item alu_act_item); 
        if (alu_exp_item.compare(alu_act_item)) begin 
            alu_correct++; 
            `uvm_info("ALU_SCB_PASS", $sformatf("Match! %s", alu_act_item.convert2string()), UVM_FULL) 
        end 
        else begin 
            alu_error++; 
            `uvm_error("ALU_SCB_FAIL", $sformatf("Mismatch: op=%s rd=x%0d rs1=0x%08h rs2=0x%08h expected=0x%08h actual=0x%08h\nExpected: %s\nActual  : %s", alu_act_item.op.name(), alu_act_item.rd, alu_act_item.rs1_val, alu_act_item.rs2_val, alu_exp_item.result, alu_act_item.result, alu_exp_item.convert2string(), alu_act_item.convert2string())) 
        end 
    endfunction : alu_check 

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("ALU_SCB", $sformatf("ALU/CTRL Checked : %0d   PASS : %0d   FAIL : %0d", alu_correct + alu_error, alu_correct, alu_error), UVM_NONE) 
        `uvm_info("MUL_SCB", $sformatf("RV32M Checked : %0d   PASS : %0d   FAIL : %0d", mul_correct + mul_error, mul_correct, mul_error), UVM_NONE)
    endfunction : report_phase

endclass : scoreboard
