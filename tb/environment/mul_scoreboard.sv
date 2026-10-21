class mul_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(mul_scoreboard)

    uvm_analysis_imp_mul_exp#(mul_seq_item, mul_scoreboard) mul_exp_imp;
    uvm_analysis_imp_mul_act#(mul_seq_item, mul_scoreboard) mul_act_imp;
    uvm_analysis_imp_rst    #(reset_item,   mul_scoreboard) rst_imp;

    mul_pending_q pend;

    int unsigned pass_count;
    int unsigned fail_count;
    int unsigned unmatched_act;
    int unsigned op_count[instr_e];

    function new(string name = "mul_scoreboard", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        mul_exp_imp = new("mul_exp_imp", this);
        mul_act_imp = new("mul_act_imp", this);
        rst_imp     = new("rst_imp",     this);
        pend        = new();
    endfunction : build_phase

    // EXPECTED from the predictor: keep it until its ACTUAL arrives
    virtual function void write_mul_exp(mul_seq_item item);
        pend.add(item);
    endfunction : write_mul_exp

    //ACTUAL from the monitor: find its EXPECTED and compare
    virtual function void write_mul_act(mul_seq_item act_item);
        mul_seq_item exp_item;
        if (!pend.take(act_item, exp_item)) begin
            unmatched_act++;
            `uvm_error("MUL_SCB", $sformatf("ACTUAL RV32M op with no EXPECTED (pc=0x%08h instr=0x%08h): %s", act_item.pc, act_item.instr.raw, act_item.convert2string()))
            return;
        end
        compare(exp_item, act_item);
    endfunction : write_mul_act

    virtual function void write_rst(reset_item rst_item);
        if (rst_item.reset_state == 1'b0) pend.flush();
    endfunction : write_rst

    protected virtual function void compare(mul_seq_item exp_item, mul_seq_item act_item);
        bit ok;

        ok = (act_item.instr.raw === exp_item.instr.raw) &&
             (act_item.pc        === exp_item.pc)        &&
             (act_item.rs1_val   === exp_item.rs1_val)   &&
             (act_item.rs2_val   === exp_item.rs2_val)   &&
             (act_item.result    === exp_item.result)    &&
             (act_item.wb_we     === exp_item.wb_we)     &&
             (act_item.wb_waddr  === exp_item.wb_waddr);

        if (act_item.op inside {DIV, DIVU, REM, REMU}) begin 
            if (!(act_item.latency inside {[3:35]})) begin   
                ok = 0;                                      
                `uvm_error("MUL_SCB", $sformatf("DIV/REM latency out of range [3..35]: op=%s latency=%0d cycles", act_item.op.name(), act_item.latency)) 
            end                                              
        end    

        if (op_count.exists(act_item.op)) op_count[act_item.op]++;
        else                              op_count[act_item.op] = 1;

        if (ok) begin
            pass_count++;
            `uvm_info("MUL_SCB", $sformatf("PASS %-6s rs1=0x%08h rs2=0x%08h expected=0x%08h actual=0x%08h rd=x%0d",
                      act_item.op.name(), act_item.rs1_val, act_item.rs2_val,
                      exp_item.result, act_item.result, act_item.rd), UVM_MEDIUM)
        end
        else begin
            fail_count++;
            `uvm_error("MUL_SCB", $sformatf("FAIL %-6s instr=0x%08h rs1=0x%08h rs2=0x%08h expected=0x%08h actual=0x%08h | wb_we=%0b (exp %0b) wb_waddr=%0d (exp %0d)",
                       act_item.op.name(), act_item.instr.raw, act_item.rs1_val, act_item.rs2_val,
                       exp_item.result, act_item.result,
                       act_item.wb_we, exp_item.wb_we, act_item.wb_waddr, exp_item.wb_waddr))
        end
    endfunction : compare

    virtual function void check_phase(uvm_phase phase);
        super.check_phase(phase);
        if (pass_count + fail_count == 0)
            `uvm_warning("MUL_SCB", "No MUL/MULH/MULHSU/MULHU/DIV/DIVU/REM/REMU instruction was checked in this test")
        `uvm_info("MUL_SCB", $sformatf("EXPECTED still pending at end (wrong-path or in flight): %0d", pend.q.size()), UVM_LOW)
    endfunction : check_phase

    virtual function void report_phase(uvm_phase phase);
        string s;
        super.report_phase(phase);
        s = "\n-------------- RV32M MUL/DIV SCOREBOARD SUMMARY ----------\n";
        s = {s, $sformatf("  Checked : %0d   PASS : %0d   FAIL : %0d   ACTUAL without EXPECTED : %0d\n",
                          pass_count + fail_count, pass_count, fail_count, unmatched_act)};
        s = {s, $sformatf("  Wrong-path EXPECTED dropped : %0d\n", pend.squashed)};
        foreach (op_count[op])
            s = {s, $sformatf("  %-6s : %0d\n", op.name(), op_count[op])};
        s = {s, "---------------------------------------------------------"};
        `uvm_info("MUL_SCB", s, UVM_NONE)
    endfunction : report_phase

endclass : mul_scoreboard
