// ============================================================================
// File        : reg_file_scoreboard.sv
// Author      : Mahmoud Saeed Ghamry
// Email       : mahmoudghamry1999@gmail.com
// Date        : September 29, 2026
// Description : UVM Scoreboard for the cv32e40p register file
//
//   Reference model:
//     - mem[0]  = 32'h0 always (R0 is hardwired to 0)
//     - mem[1..15] updated by writes (W2 has higher priority than W1)
//     - Read data is combinatorial from mem[]
//
//   Checks performed every clock:
//     1. rdata_a_o matches reference mem[raddr_a]
//     2. rdata_b_o matches reference mem[raddr_b]
//     3. rdata_c_o matches reference mem[raddr_c]
//     4. W2 > W1 priority when both write same address
//
//   Output file:  sim/scoreboard_log.txt
//     - Every FAIL entry logged with timestamp, port, address, expected, actual
//     - Every PASS entry logged at end with summary
// ============================================================================

class reg_file_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(reg_file_scoreboard)

    // TLM Analysis export – receives items from monitor
    uvm_analysis_imp #(reg_file_seq_item, reg_file_scoreboard) analysis_export;
    uvm_analysis_imp_rf_rst #(reset_item, reg_file_scoreboard) rst_imp;

    // -------------------------------------------------------------------------
    // Reference model memory (integer registers only)
    // -------------------------------------------------------------------------
    localparam ADDR_W      = 6;
    localparam DATA_W      = 32;
    localparam NUM_INT_REG = 2 ** (ADDR_W - 1);   // 32 integer registers

    logic [DATA_W-1:0] ref_mem [NUM_INT_REG];

    // -------------------------------------------------------------------------
    // Statistics
    // -------------------------------------------------------------------------
    int unsigned pass_count = 0;
    int unsigned fail_count = 0;
    int unsigned cycle_count = 0;

    // -------------------------------------------------------------------------
    // File handle for logging
    // -------------------------------------------------------------------------
    integer log_fd;

    // -------------------------------------------------------------------------
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // -------------------------------------------------------------------------
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        analysis_export = new("analysis_export", this);
        rst_imp = new("rst_imp", this);
    endfunction

    // -------------------------------------------------------------------------
    function void start_of_simulation_phase(uvm_phase phase);
        // Initialise reference memory (reset values)
        foreach (ref_mem[i]) ref_mem[i] = '0;
        `uvm_info(get_type_name(), "Reference memory initialised to 0", UVM_LOW)

        // Open log file (overwrite each run)
        log_fd = $fopen("scoreboard_log.txt", "w");
        if (log_fd == 0)
            `uvm_fatal(get_type_name(), "Cannot open scoreboard_log.txt for writing!")

        // Write header
        $fdisplay(log_fd, "========================================================");
        $fdisplay(log_fd, "  REGISTER FILE SCOREBOARD LOG");
        $fdisplay(log_fd, "  DUT : cv32e40p_register_file_ff");
        $fdisplay(log_fd, "  Date: %0t", $time);
        $fdisplay(log_fd, "========================================================");
        $fdisplay(log_fd, "%-8s  %-6s  %-5s  %-4s  %-10s  %-10s  %s",
                  "TIME(ns)", "RESULT", "PORT", "ADDR", "EXPECTED", "ACTUAL", "DETAILS");
        $fdisplay(log_fd, "--------------------------------------------------------");
    endfunction

    // -------------------------------------------------------------------------
    // Called by the analysis port every time the monitor writes a transaction
    // -------------------------------------------------------------------------
    function void write(reg_file_seq_item item);
        cycle_count++;

        // FF-based register file timing:
        //   - rdata_o is combinatorial: reflects mem[] BEFORE this cycle's write
        //   - The write (we) latches on posedge clk and is visible NEXT cycle
        //   - Monitor samples rdata at posedge-#1step → sees OLD mem value
        //
        //   Correct order: CHECK against current ref_mem (old) → then UPDATE ref_mem

        // Log transaction inputs to file
        $fdisplay(log_fd, "");
        $fdisplay(log_fd, "-- Cycle %0d @ %0t ns --  WA[%0d]=0x%08h we_a=%0b | WB[%0d]=0x%08h we_b=%0b",
                  cycle_count, $time/1000,
                  item.waddr_a, item.wdata_a, item.we_a,
                  item.waddr_b, item.wdata_b, item.we_b);

        // ---- 1. Check read ports against PRE-WRITE reference ----
        check_read_port("A", item.raddr_a, item.rdata_a);
        check_read_port("B", item.raddr_b, item.rdata_b);
        check_read_port("C", item.raddr_c, item.rdata_c);

        // ---- 2. Update reference model with THIS cycle's write (visible next cycle) ----
        update_ref_model(item);

    endfunction

    function void write_rf_rst(reset_item item);
        if (!item.reset_state) begin
            foreach (ref_mem[i]) ref_mem[i] = '0;
            $fdisplay(log_fd, "-- Reset asserted @ %0t ns; reference memory cleared --", $time/1000);
        end
    endfunction

    // -------------------------------------------------------------------------
    // Update internal reference model based on the current transaction
    // -------------------------------------------------------------------------
    function void update_ref_model(reg_file_seq_item item);
        // W2 (port B) – higher priority
        if (item.we_b && (item.waddr_b != '0)) begin
            ref_mem[item.waddr_b] = item.wdata_b;
        end
        // W1 (port A) – only if W2 is not writing the same address
        if (item.we_a && (item.waddr_a != '0)) begin
            if (!(item.we_b && (item.waddr_b == item.waddr_a))) begin
                ref_mem[item.waddr_a] = item.wdata_a;
            end
        end
        // Guarantee R0 = 0
        ref_mem[0] = '0;
    endfunction

    // -------------------------------------------------------------------------
    // Compare one read port against reference memory
    // -------------------------------------------------------------------------
    function void check_read_port(
        string             port_name,
        logic [ADDR_W-1:0] raddr,
        logic [DATA_W-1:0] rdata_actual
    );
        logic [DATA_W-1:0] rdata_expected;
        rdata_expected = ref_mem[raddr];

        if (rdata_actual !== rdata_expected) begin
            // ---- UVM error to transcript ----
            `uvm_error(get_type_name(),
                $sformatf("FAIL Port %s | addr=0x%02h | expected=0x%08h | got=0x%08h",
                    port_name, raddr, rdata_expected, rdata_actual))

            // ---- Write FAIL to log file ----
            $fdisplay(log_fd, "%-8t  %-6s  %-5s  0x%02h  0x%08h  0x%08h  MISMATCH",
                      $time, "FAIL", port_name, raddr, rdata_expected, rdata_actual);
            fail_count++;

        end else begin
            `uvm_info(get_type_name(),
                $sformatf("PASS Port %s | addr=0x%02h | data=0x%08h",
                    port_name, raddr, rdata_actual), UVM_HIGH)

            // ---- Write PASS to log file ----
            $fdisplay(log_fd, "%-8t  %-6s  %-5s  0x%02h  0x%08h  0x%08h  OK",
                      $time, "PASS", port_name, raddr, rdata_expected, rdata_actual);
            pass_count++;
        end
    endfunction

    // -------------------------------------------------------------------------
    function void report_phase(uvm_phase phase);
        // Write summary to log file
        $fdisplay(log_fd, "");
        $fdisplay(log_fd, "========================================================");
        $fdisplay(log_fd, "  SCOREBOARD SUMMARY");
        $fdisplay(log_fd, "  Cycles checked : %0d", cycle_count);
        $fdisplay(log_fd, "  PASS           : %0d", pass_count);
        $fdisplay(log_fd, "  FAIL           : %0d", fail_count);
        if (fail_count == 0)
            $fdisplay(log_fd, "  RESULT         : *** TEST PASSED ***");
        else
            $fdisplay(log_fd, "  RESULT         : *** TEST FAILED ***");
        $fdisplay(log_fd, "========================================================");
        $fclose(log_fd);

        // UVM transcript summary
        `uvm_info(get_type_name(),
            $sformatf("\n========================================\n  SCOREBOARD SUMMARY\n  PASS: %0d\n  FAIL: %0d\n========================================",
                pass_count, fail_count),
            UVM_NONE)

        if (fail_count > 0)
            `uvm_error(get_type_name(),
                $sformatf("TEST FAILED: %0d mismatches detected – see scoreboard_log.txt", fail_count))
        else
            `uvm_info(get_type_name(), "TEST PASSED: All checks OK", UVM_NONE)
    endfunction

endclass : reg_file_scoreboard
