class scoreboard extends uvm_scoreboard;
    `uvm_component_utils(scoreboard)

    // data exports
    uvm_analysis_export #(data_seq_item)     data_act_exp;
    uvm_analysis_export #(data_seq_item)     data_exp_exp;
    uvm_analysis_export #(reg_file_seq_item) rf_act_exp;

    // data fifos
    uvm_tlm_analysis_fifo #(data_seq_item)     data_act_fifo;
    uvm_tlm_analysis_fifo #(data_seq_item)     data_exp_fifo;
    uvm_tlm_analysis_fifo #(reg_file_seq_item) rf_act_fifo;

    // reset imp
    uvm_analysis_imp_rst #(reset_item, scoreboard) rst_imp;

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

        data_act_fifo = new("data_act_fifo", this);
        data_exp_fifo = new("data_exp_fifo", this);
        rf_act_fifo   = new("rf_act_fifo",   this);

        rst_imp   = new("rst_imp", this);
        rst_event = new("rst_event");
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        data_act_exp.connect(data_act_fifo.analysis_export);
        data_exp_exp.connect(data_exp_fifo.analysis_export);
        rf_act_exp.connect(rf_act_fifo.analysis_export);
    endfunction

    // reset handler
    virtual function void write_rst(reset_item rst_item);
        if (rst_item.reset_state == 1'b0) begin
            data_act_fifo.flush();
            data_exp_fifo.flush();
            rf_act_fifo.flush();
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
    endtask : data_check

    protected task rf_check();
        reg_file_seq_item item;
        forever begin
            rf_act_fifo.get(item);

            // 1. Check read ports against pre-write reference values
            if (item.raddr_a < 32) begin
                if (item.rdata_a !== ref_reg_file[item.raddr_a]) begin
                    rf_error++;
                    `uvm_error("RF_SCB_FAIL", $sformatf("Mismatch Port A: addr=0x%02h expected=0x%08h got=0x%08h", item.raddr_a, ref_reg_file[item.raddr_a], item.rdata_a))
                end else begin
                    rf_correct++;
                end
            end

            if (item.raddr_b < 32) begin
                if (item.rdata_b !== ref_reg_file[item.raddr_b]) begin
                    rf_error++;
                    `uvm_error("RF_SCB_FAIL", $sformatf("Mismatch Port B: addr=0x%02h expected=0x%08h got=0x%08h", item.raddr_b, ref_reg_file[item.raddr_b], item.rdata_b))
                end else begin
                    rf_correct++;
                end
            end

            if (item.raddr_c < 32) begin
                if (item.rdata_c !== ref_reg_file[item.raddr_c]) begin
                    rf_error++;
                    `uvm_error("RF_SCB_FAIL", $sformatf("Mismatch Port C: addr=0x%02h expected=0x%08h got=0x%08h", item.raddr_c, ref_reg_file[item.raddr_c], item.rdata_c))
                end else begin
                    rf_correct++;
                end
            end

            // 2. Update reference model (Port B > Port A priority)
            if (item.we_b && (item.waddr_b != 0) && (item.waddr_b < 32)) begin
                ref_reg_file[item.waddr_b] = item.wdata_b;
            end
            if (item.we_a && (item.waddr_a != 0) && (item.waddr_a < 32)) begin
                if (!(item.we_b && (item.waddr_b == item.waddr_a))) begin
                    ref_reg_file[item.waddr_a] = item.wdata_a;
                end
            end
            ref_reg_file[0] = 32'b0;
        end
    endtask : rf_check

endclass : scoreboard
