// ============================================================================
// File        : reg_file_pkg.sv
// Author      : Mahmoud Saeed Ghamry
// Email       : mahmoudghamry1999@gmail.com
// Date        : September 29, 2026
// Description : UVM package – collects all verification class files in
//               dependency order.  Include this single file in tb_top.
// ============================================================================

`include "reg_file_if.sv"

package reg_file_pkg;

    import uvm_pkg::*;
    import shared_pkg::*;
    import base_pkg::*;
    import reset_pkg::*;
    `include "uvm_macros.svh"
    `uvm_analysis_imp_decl(_rf_rst)

    // ---- Core transaction ----
    `include "reg_file_seq_item.sv"

    // ---- Configuration ----
    `include "reg_file_agent_config.sv"

    // ---- Sequences (depend on seq_item) ----
    `include "reg_file_sequences.sv"

    // ---- Agent components ----
    `include "reg_file_driver.sv"
    `include "reg_file_monitor.sv"
    `include "reg_file_agent.sv"

    // ---- Checkers (depend on seq_item) ----
    `include "reg_file_scoreboard.sv"
    `include "reg_file_coverage.sv"

    // ---- Environment ----
    `include "reg_file_env.sv"

    // ---- Tests ----
    `include "reg_file_tests.sv"

endpackage : reg_file_pkg
