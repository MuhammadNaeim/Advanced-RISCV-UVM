// ============================================================================
// File        : reg_file_coverage_pkg.sv
// Description : Functional coverage package for register file verification
// ============================================================================

package reg_file_coverage_pkg;
  import shared_pkg::*;

  // ============================================================
  // Register File functional coverage group
  // ============================================================
  covergroup reg_file_covgp with function sample(
    input logic        we_a,
    input logic [5:0]  waddr_a,
    input logic [31:0] wdata_a,
    input logic        we_b,
    input logic [5:0]  waddr_b,
    input logic [31:0] wdata_b,
    input logic [5:0]  raddr_a,
    input logic [31:0] rdata_a,
    input logic [5:0]  raddr_b,
    input logic [31:0] rdata_b,
    input logic [5:0]  raddr_c,
    input logic [31:0] rdata_c
  );

    option.per_instance = 1;

    // ---------------------------------------------------------
    // Write Port A
    // ---------------------------------------------------------
    cp_we_a: coverpoint we_a {
        bins disabled = {0};
        bins enabled  = {1};
    }
    cp_waddr_a: coverpoint waddr_a {
        bins r0      = {6'd0};
        bins r1_r30  = {[6'd1:6'd30]};
        bins r31     = {6'd31};
    }
    cp_wdata_a: coverpoint wdata_a iff (we_a == 1) {
        bins zero     = {32'h0};
        bins all_ones = {32'hFFFF_FFFF};
        bins walking1 = {32'h0000_0001, 32'h0000_0002, 32'h0000_0004, 32'h0000_0008, 32'h8000_0000};
        bins other    = default;
    }
    cx_wen_addr_a: cross cp_we_a, cp_waddr_a;

    // ---------------------------------------------------------
    // Write Port B
    // ---------------------------------------------------------
    cp_we_b: coverpoint we_b {
        bins disabled = {0};
        bins enabled  = {1};
    }
    cp_waddr_b: coverpoint waddr_b {
        bins r0      = {6'd0};
        bins r1_r30  = {[6'd1:6'd30]};
        bins r31     = {6'd31};
    }
    cp_wdata_b: coverpoint wdata_b iff (we_b == 1) {
        bins zero     = {32'h0};
        bins all_ones = {32'hFFFF_FFFF};
        bins walking1 = {32'h0000_0001, 32'h0000_0002, 32'h0000_0004, 32'h0000_0008, 32'h8000_0000};
        bins other    = default;
    }
    cx_wen_addr_b: cross cp_we_b, cp_waddr_b;

    // ---------------------------------------------------------
    // Read Ports
    // ---------------------------------------------------------
    cp_raddr_a: coverpoint raddr_a {
        bins r0      = {6'd0};
        bins r1_r30  = {[6'd1:6'd30]};
        bins r31     = {6'd31};
    }
    cp_raddr_b: coverpoint raddr_b {
        bins r0      = {6'd0};
        bins r1_r30  = {[6'd1:6'd30]};
        bins r31     = {6'd31};
    }
    cp_raddr_c: coverpoint raddr_c {
        bins r0      = {6'd0};
        bins r1_r30  = {[6'd1:6'd30]};
        bins r31     = {6'd31};
    }

    // ---------------------------------------------------------
    // Dual Write Scenarios
    // ---------------------------------------------------------
    cp_both_we: coverpoint {we_a, we_b} {
        bins none    = {2'b00};
        bins wa_only = {2'b10};
        bins wb_only = {2'b01};
        bins both    = {2'b11};
    }
    cp_same_addr: coverpoint (we_a && we_b && (waddr_a == waddr_b)) {
        bins different_addr = {0};
        bins same_addr      = {1};
    }
    cx_dual_write: cross cp_both_we, cp_same_addr {
        ignore_bins illegal_same_addr_none    = binsof(cp_both_we) intersect {2'b00} && binsof(cp_same_addr.same_addr);
        ignore_bins illegal_same_addr_wa_only = binsof(cp_both_we) intersect {2'b10} && binsof(cp_same_addr.same_addr);
        ignore_bins illegal_same_addr_wb_only = binsof(cp_both_we) intersect {2'b01} && binsof(cp_same_addr.same_addr);
    }

    // ---------------------------------------------------------
    // R0 Write Attempt
    // ---------------------------------------------------------
    cp_wa_to_r0: coverpoint (we_a && (waddr_a == 6'd0)) {
        bins no_attempt  = {0};
        bins attempted   = {1};
    }
    cp_wb_to_r0: coverpoint (we_b && (waddr_b == 6'd0)) {
        bins no_attempt  = {0};
        bins attempted   = {1};
    }

    // ---------------------------------------------------------
    // Read-During-Write
    // ---------------------------------------------------------
    cp_rdw_a: coverpoint (we_a && (waddr_a == raddr_a)) {
        bins no_rdw = {0};
        bins rdw    = {1};
    }
    cp_rdw_b: coverpoint (we_b && (waddr_b == raddr_b)) {
        bins no_rdw = {0};
        bins rdw    = {1};
    }
    cp_rdw_c: coverpoint ((we_a && (waddr_a == raddr_c)) || (we_b && (waddr_b == raddr_c))) {
        bins no_rdw = {0};
        bins rdw    = {1};
    }

  endgroup : reg_file_covgp

endpackage : reg_file_coverage_pkg
