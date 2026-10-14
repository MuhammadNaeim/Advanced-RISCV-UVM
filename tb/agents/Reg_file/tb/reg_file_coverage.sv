// ============================================================================
// File        : reg_file_coverage.sv
// Author      : Mahmoud Saeed Ghamry
// Email       : mahmoudghamry1999@gmail.com
// Date        : September 29, 2026
// Description : Functional coverage collector for the register file (100% Coverage)
// ============================================================================

`uvm_analysis_imp_decl(_cov)

class reg_file_coverage extends uvm_subscriber #(reg_file_seq_item);

    `uvm_component_utils(reg_file_coverage)

    localparam ADDR_W      = 6;  // 6 bits for 32 integer registers
    localparam DATA_W      = 32;

    reg_file_seq_item current_item;

    // -------------------------------------------------------------------------
    // Covergroup: Write Port A
    // -------------------------------------------------------------------------
    covergroup cg_write_port_a;
        cp_we_a: coverpoint current_item.we_a {
            bins disabled = {0};
            bins enabled  = {1};
        }
        cp_waddr_a: coverpoint current_item.waddr_a {
            bins r0      = {6'd0};
            bins r1_r30  = {[6'd1:6'd30]};
            bins r31     = {6'd31};
        }
        cp_wdata_a: coverpoint current_item.wdata_a {
            bins zero     = {32'h0};
            bins all_ones = {32'hFFFF_FFFF};
            bins walking1 = {32'h0000_0001, 32'h0000_0002, 32'h0000_0004, 32'h0000_0008, 32'h8000_0000};
            bins other    = default;
        }
        cx_wen_addr_a: cross cp_we_a, cp_waddr_a;
    endgroup : cg_write_port_a

    // -------------------------------------------------------------------------
    // Covergroup: Write Port B
    // -------------------------------------------------------------------------
    covergroup cg_write_port_b;
        cp_we_b: coverpoint current_item.we_b {
            bins disabled = {0};
            bins enabled  = {1};
        }
        cp_waddr_b: coverpoint current_item.waddr_b {
            bins r0      = {6'd0};
            bins r1_r30  = {[6'd1:6'd30]};
            bins r31     = {6'd31};
        }
        cp_wdata_b: coverpoint current_item.wdata_b {
            bins zero     = {32'h0};
            bins all_ones = {32'hFFFF_FFFF};
            bins walking1 = {32'h0000_0001, 32'h0000_0002, 32'h0000_0004, 32'h0000_0008, 32'h8000_0000};
            bins other    = default;
        }
        cx_wen_addr_b: cross cp_we_b, cp_waddr_b;
    endgroup : cg_write_port_b

    // -------------------------------------------------------------------------
    // Covergroup: Read Ports
    // -------------------------------------------------------------------------
    covergroup cg_read_ports;
        cp_raddr_a: coverpoint current_item.raddr_a {
            bins r0      = {6'd0};
            bins r1_r30  = {[6'd1:6'd30]};
            bins r31     = {6'd31};
        }
        cp_raddr_b: coverpoint current_item.raddr_b {
            bins r0      = {6'd0};
            bins r1_r30  = {[6'd1:6'd30]};
            bins r31     = {6'd31};
        }
        cp_raddr_c: coverpoint current_item.raddr_c {
            bins r0      = {6'd0};
            bins r1_r30  = {[6'd1:6'd30]};
            bins r31     = {6'd31};
        }
    endgroup : cg_read_ports

    // -------------------------------------------------------------------------
    // Covergroup: Dual-Write Scenarios
    // -------------------------------------------------------------------------
    covergroup cg_dual_write;
        cp_both_we: coverpoint {current_item.we_a, current_item.we_b} {
            bins none    = {2'b00};
            bins wa_only = {2'b10};
            bins wb_only = {2'b01};
            bins both    = {2'b11};
        }
        cp_same_addr: coverpoint
            (current_item.we_a && current_item.we_b &&
             (current_item.waddr_a == current_item.waddr_b)) {
            bins different_addr = {0};
            bins same_addr      = {1};
        }
        cx_dual_write: cross cp_both_we, cp_same_addr {
            ignore_bins illegal_same_addr_none    = binsof(cp_both_we) intersect {2'b00} && binsof(cp_same_addr.same_addr);
            ignore_bins illegal_same_addr_wa_only = binsof(cp_both_we) intersect {2'b10} && binsof(cp_same_addr.same_addr);
            ignore_bins illegal_same_addr_wb_only = binsof(cp_both_we) intersect {2'b01} && binsof(cp_same_addr.same_addr);
        }
    endgroup : cg_dual_write

    // -------------------------------------------------------------------------
    // Covergroup: R0 Write Attempt
    // -------------------------------------------------------------------------
    covergroup cg_r0_write_attempt;
        cp_wa_to_r0: coverpoint (current_item.we_a && (current_item.waddr_a == 6'd0)) {
            bins no_attempt  = {0};
            bins attempted   = {1};
        }
        cp_wb_to_r0: coverpoint (current_item.we_b && (current_item.waddr_b == 6'd0)) {
            bins no_attempt  = {0};
            bins attempted   = {1};
        }
    endgroup : cg_r0_write_attempt

    // -------------------------------------------------------------------------
    // Covergroup: Read-During-Write (same cycle, same address)
    // -------------------------------------------------------------------------
    covergroup cg_read_during_write;
        cp_rdw_a: coverpoint
            (current_item.we_a && (current_item.waddr_a == current_item.raddr_a)) {
            bins no_rdw = {0};
            bins rdw    = {1};
        }
        cp_rdw_b: coverpoint
            (current_item.we_b && (current_item.waddr_b == current_item.raddr_b)) {
            bins no_rdw = {0};
            bins rdw    = {1};
        }
        cp_rdw_c: coverpoint
            ((current_item.we_a && (current_item.waddr_a == current_item.raddr_c)) ||
             (current_item.we_b && (current_item.waddr_b == current_item.raddr_c))) {
            bins no_rdw = {0};
            bins rdw    = {1};
        }
    endgroup : cg_read_during_write

    // -------------------------------------------------------------------------
    function new(string name, uvm_component parent);
        super.new(name, parent);
        cg_write_port_a      = new();
        cg_write_port_b      = new();
        cg_read_ports        = new();
        cg_dual_write        = new();
        cg_r0_write_attempt  = new();
        cg_read_during_write = new();
    endfunction

    // -------------------------------------------------------------------------
    function void write(reg_file_seq_item t);
        current_item = t;
        cg_write_port_a.sample();
        cg_write_port_b.sample();
        cg_read_ports.sample();
        cg_dual_write.sample();
        cg_r0_write_attempt.sample();
        cg_read_during_write.sample();
    endfunction

    // -------------------------------------------------------------------------
    function void report_phase(uvm_phase phase);
        `uvm_info(get_type_name(), "=== Functional Coverage Report ===", UVM_NONE)
        `uvm_info(get_type_name(), $sformatf("  Write Port A     : %0.2f%%", cg_write_port_a.get_coverage()),     UVM_NONE)
        `uvm_info(get_type_name(), $sformatf("  Write Port B     : %0.2f%%", cg_write_port_b.get_coverage()),     UVM_NONE)
        `uvm_info(get_type_name(), $sformatf("  Read Ports       : %0.2f%%", cg_read_ports.get_coverage()),       UVM_NONE)
        `uvm_info(get_type_name(), $sformatf("  Dual Write       : %0.2f%%", cg_dual_write.get_coverage()),       UVM_NONE)
        `uvm_info(get_type_name(), $sformatf("  R0 Write Attempt : %0.2f%%", cg_r0_write_attempt.get_coverage()), UVM_NONE)
        `uvm_info(get_type_name(), $sformatf("  Read-During-Write: %0.2f%%", cg_read_during_write.get_coverage()), UVM_NONE)
    endfunction

endclass : reg_file_coverage
