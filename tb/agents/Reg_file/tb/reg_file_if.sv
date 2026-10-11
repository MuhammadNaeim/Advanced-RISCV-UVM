// ============================================================================
// File        : reg_file_if.sv
// Author      : Mahmoud Saeed Ghamry
// Email       : mahmoudghamry1999@gmail.com
// Date        : September 29, 2026
// Description : SystemVerilog Interface for cv32e40p_register_file
//               - 3 read ports  (raddr_a/b/c -> rdata_a/b/c)
//               - 2 write ports (waddr_a/b, wdata_a/b, we_a/b)
//               - Write port W2 has higher priority over W1
// ============================================================================

`timescale 1ns/1ps

interface reg_file_if #(
    parameter ADDR_WIDTH = 5,
    parameter DATA_WIDTH = 32
)(
    input logic clk,
    input logic rst_n
);

    // -------------------------------------------------------------------------
    // DUT Signals
    // -------------------------------------------------------------------------
    logic                  scan_cg_en_i;

    // Read port A
    logic [ADDR_WIDTH-1:0] raddr_a_i;
    logic [DATA_WIDTH-1:0] rdata_a_o;

    // Read port B
    logic [ADDR_WIDTH-1:0] raddr_b_i;
    logic [DATA_WIDTH-1:0] rdata_b_o;

    // Read port C
    logic [ADDR_WIDTH-1:0] raddr_c_i;
    logic [DATA_WIDTH-1:0] rdata_c_o;

    // Write port A (lower priority)
    logic [ADDR_WIDTH-1:0] waddr_a_i;
    logic [DATA_WIDTH-1:0] wdata_a_i;
    logic                  we_a_i;

    // Write port B (higher priority)
    logic [ADDR_WIDTH-1:0] waddr_b_i;
    logic [DATA_WIDTH-1:0] wdata_b_i;
    logic                  we_b_i;

    // -------------------------------------------------------------------------
    // Clocking Block – driver uses posedge, sample outputs with #1 step
    // -------------------------------------------------------------------------
    clocking driver_cb @(posedge clk);
        default input  #1step
                output #1ns;

        output scan_cg_en_i;
        output raddr_a_i;
        output raddr_b_i;
        output raddr_c_i;
        output waddr_a_i;
        output wdata_a_i;
        output we_a_i;
        output waddr_b_i;
        output wdata_b_i;
        output we_b_i;

        input  rdata_a_o;
        input  rdata_b_o;
        input  rdata_c_o;
    endclocking

    // Monitor clocking block – observe everything
    clocking monitor_cb @(posedge clk);
        default input #1step;

        input scan_cg_en_i;
        input raddr_a_i;
        input raddr_b_i;
        input raddr_c_i;
        input waddr_a_i;
        input wdata_a_i;
        input we_a_i;
        input waddr_b_i;
        input wdata_b_i;
        input we_b_i;
        input rdata_a_o;
        input rdata_b_o;
        input rdata_c_o;
    endclocking

    // -------------------------------------------------------------------------
    // Modports
    // -------------------------------------------------------------------------
    modport drv_mp  (clocking driver_cb,  input clk, input rst_n);
    modport mon_mp  (clocking monitor_cb, input clk, input rst_n);

    // =========================================================================
    // SYSTEMVERILOG ASSERTIONS (SVA)
    // =========================================================================
    `ifndef DISABLE_SVA

    // -------------------------------------------------------------------------
    // 1. R0 Hardwired Zero Checks (Combinatorial / Concurrent)
    // -------------------------------------------------------------------------
    property p_r0_zero_read_a;
        @(posedge clk) disable iff (!rst_n)
        (raddr_a_i == '0) |-> (rdata_a_o == '0);
    endproperty
    assert_r0_zero_read_a: assert property (p_r0_zero_read_a)
        else $error("[SVA FAIL] Read Port A from R0 returned non-zero value: 0x%0h", rdata_a_o);
    cover_r0_zero_read_a: cover property (p_r0_zero_read_a);

    property p_r0_zero_read_b;
        @(posedge clk) disable iff (!rst_n)
        (raddr_b_i == '0) |-> (rdata_b_o == '0);
    endproperty
    assert_r0_zero_read_b: assert property (p_r0_zero_read_b)
        else $error("[SVA FAIL] Read Port B from R0 returned non-zero value: 0x%0h", rdata_b_o);
    cover_r0_zero_read_b: cover property (p_r0_zero_read_b);

    property p_r0_zero_read_c;
        @(posedge clk) disable iff (!rst_n)
        (raddr_c_i == '0) |-> (rdata_c_o == '0);
    endproperty
    assert_r0_zero_read_c: assert property (p_r0_zero_read_c)
        else $error("[SVA FAIL] Read Port C from R0 returned non-zero value: 0x%0h", rdata_c_o);
    cover_r0_zero_read_c: cover property (p_r0_zero_read_c);

    // -------------------------------------------------------------------------
    // 2. Control & Write Signal Unknown Checks ($isunknown)
    // -------------------------------------------------------------------------
    property p_no_unknown_write_en;
        @(posedge clk) disable iff (!rst_n)
        !$isunknown(we_a_i) && !$isunknown(we_b_i);
    endproperty
    assert_no_unknown_write_en: assert property (p_no_unknown_write_en)
        else $error("[SVA FAIL] Write enable signals contain X/Z state: we_a=%b, we_b=%b", we_a_i, we_b_i);

    property p_no_unknown_write_a_payload;
        @(posedge clk) disable iff (!rst_n)
        we_a_i |-> (!$isunknown(waddr_a_i) && !$isunknown(wdata_a_i));
    endproperty
    assert_no_unknown_write_a_payload: assert property (p_no_unknown_write_a_payload)
        else $error("[SVA FAIL] Port A write payload contains X/Z state: waddr_a=0x%0h, wdata_a=0x%0h", waddr_a_i, wdata_a_i);

    property p_no_unknown_write_b_payload;
        @(posedge clk) disable iff (!rst_n)
        we_b_i |-> (!$isunknown(waddr_b_i) && !$isunknown(wdata_b_i));
    endproperty
    assert_no_unknown_write_b_payload: assert property (p_no_unknown_write_b_payload)
        else $error("[SVA FAIL] Port B write payload contains X/Z state: waddr_b=0x%0h, wdata_b=0x%0h", waddr_b_i, wdata_b_i);

    // -------------------------------------------------------------------------
    // 3. Sequential Write-to-Read Data Consistency Checks
    // -------------------------------------------------------------------------
    // Single write on Port B (higher priority) -> Read back on next cycle on Port A
    property p_write_b_read_a_next_cycle;
        logic [ADDR_WIDTH-1:0] wr_addr;
        logic [DATA_WIDTH-1:0] wr_data;
        @(posedge clk) disable iff (!rst_n)
        (we_b_i && (waddr_b_i != '0), wr_addr = waddr_b_i, wr_data = wdata_b_i)
        ##1 (raddr_a_i == wr_addr && !we_b_i && (!we_a_i || waddr_a_i != wr_addr)) |-> (rdata_a_o == wr_data);
    endproperty
    assert_write_b_read_a_next_cycle: assert property (p_write_b_read_a_next_cycle)
        else $error("[SVA FAIL] Read back mismatch on Port A after Port B write");
    cover_write_b_read_a_next_cycle: cover property (p_write_b_read_a_next_cycle);

    // Single write on Port A -> Read back on next cycle on Port B
    property p_write_a_read_b_next_cycle;
        logic [ADDR_WIDTH-1:0] wr_addr;
        logic [DATA_WIDTH-1:0] wr_data;
        @(posedge clk) disable iff (!rst_n)
        (we_a_i && !we_b_i && (waddr_a_i != '0), wr_addr = waddr_a_i, wr_data = wdata_a_i)
        ##1 (raddr_b_i == wr_addr && !we_b_i && (!we_a_i || waddr_a_i != wr_addr)) |-> (rdata_b_o == wr_data);
    endproperty
    assert_write_a_read_b_next_cycle: assert property (p_write_a_read_b_next_cycle)
        else $error("[SVA FAIL] Read back mismatch on Port B after Port A write");
    cover_write_a_read_b_next_cycle: cover property (p_write_a_read_b_next_cycle);

    // -------------------------------------------------------------------------
    // 4. Dual Write Priority Check (Port B wins over Port A for same address)
    // -------------------------------------------------------------------------
    property p_dual_write_priority;
        logic [ADDR_WIDTH-1:0] wr_addr;
        logic [DATA_WIDTH-1:0] wr_b_data;
        @(posedge clk) disable iff (!rst_n)
        (we_a_i && we_b_i && (waddr_a_i == waddr_b_i) && (waddr_b_i != '0), wr_addr = waddr_b_i, wr_b_data = wdata_b_i)
        ##1 (raddr_c_i == wr_addr && !we_b_i && (!we_a_i || waddr_a_i != wr_addr)) |-> (rdata_c_o == wr_b_data);
    endproperty
    assert_dual_write_priority: assert property (p_dual_write_priority)
        else $error("[SVA FAIL] Dual write priority check failed: Port B data did not overwrite Port A");
    cover_dual_write_priority: cover property (p_dual_write_priority);

    `endif // DISABLE_SVA

endinterface : reg_file_if
