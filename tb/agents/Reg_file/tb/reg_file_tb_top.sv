// ============================================================================
// File        : reg_file_tb_top.sv
// Author      : Mahmoud Saeed Ghamry
// Email       : mahmoudghamry1999@gmail.com
// Date        : September 29, 2026
// Description : Top-level testbench module for cv32e40p_register_file_ff
//
//   Responsibilities:
//     - Generates clock and reset
//     - Instantiates the DUT and the interface
//     - Passes the virtual interface to UVM config_db
//     - Calls run_test() to kick off UVM
// ============================================================================

`timescale 1ns/1ps

// Import UVM and the verification package
import uvm_pkg::*;
`include "uvm_macros.svh"
import reg_file_pkg::*;

module reg_file_tb_top;

    // =========================================================================
    // Parameters (match DUT)
    // =========================================================================
    localparam ADDR_WIDTH = 6;
    localparam DATA_WIDTH = 32;
    localparam FPU        = 0;
    localparam ZFINX      = 0;

    // =========================================================================
    // Clock & Reset generation
    // =========================================================================
    logic clk;
    logic rst_n;

    // 10 ns period -> 100 MHz
    initial clk = 1'b0;
    always #5ns clk = ~clk;

    // Reset: assert for 10 cycles, then release
    initial begin
        rst_n = 1'b0;
        repeat (10) @(posedge clk);
        @(negedge clk);      // deassert on falling edge to avoid setup issues
        rst_n = 1'b1;
        `uvm_info("TB_TOP", "Reset deasserted", UVM_NONE)
    end

    // =========================================================================
    // Interface instantiation
    // =========================================================================
    reg_file_if #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH)
    ) dut_if (
        .clk  (clk),
        .rst_n(rst_n)
    );

    // =========================================================================
    // DUT instantiation – flip-flop based register file
    // =========================================================================
    cv32e40p_register_file #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .FPU       (FPU),
        .ZFINX     (ZFINX)
    ) dut (
        .clk          (dut_if.clk),
        .rst_n        (dut_if.rst_n),
        .scan_cg_en_i (dut_if.scan_cg_en_i),

        .raddr_a_i    (dut_if.raddr_a_i),
        .rdata_a_o    (dut_if.rdata_a_o),

        .raddr_b_i    (dut_if.raddr_b_i),
        .rdata_b_o    (dut_if.rdata_b_o),

        .raddr_c_i    (dut_if.raddr_c_i),
        .rdata_c_o    (dut_if.rdata_c_o),

        .waddr_a_i    (dut_if.waddr_a_i),
        .wdata_a_i    (dut_if.wdata_a_i),
        .we_a_i       (dut_if.we_a_i),

        .waddr_b_i    (dut_if.waddr_b_i),
        .wdata_b_i    (dut_if.wdata_b_i),
        .we_b_i       (dut_if.we_b_i)
    );

    // =========================================================================
    // UVM configuration and test launch
    // =========================================================================
    initial begin
        // Put the virtual interface into config_db so agents can retrieve it
        uvm_config_db #(virtual reg_file_if #(.ADDR_WIDTH(6), .DATA_WIDTH(32)))::set(
            null,           // context (null = global)
            "uvm_test_top.*", // path
            "vif",          // key
            dut_if          // value
        );

        // Start UVM – test name comes from +UVM_TESTNAME plusarg
        // Default test: reg_file_full_test
        run_test("reg_file_full_test");
    end

    // =========================================================================
    // Timeout watchdog – kill simulation if it hangs
    // =========================================================================
    initial begin
        #500us;
        `uvm_fatal("TIMEOUT", "Simulation exceeded 500us – watchdog timeout!")
    end

    // =========================================================================
    // Waveform dump (optional, comment out if not needed)
    // =========================================================================
    `ifdef DUMP_WAVES
    initial begin
        $dumpfile("reg_file_tb.vcd");
        $dumpvars(0, reg_file_tb_top);
    end
    `endif

endmodule : reg_file_tb_top
