// ============================================================================
// File        : reg_file_monitor.sv
// Author      : Mahmoud Saeed Ghamry
// Email       : mahmoudghamry1999@gmail.com
// Date        : September 29, 2026
// Description : UVM Monitor for the cv32e40p register file
//               - Observes DUT interface every clock cycle
//               - Reconstructs transactions and broadcasts via TLM port
// ============================================================================

class reg_file_monitor extends uvm_monitor;

    `uvm_component_utils(reg_file_monitor)

    // TLM Analysis Port – connects to scoreboard and coverage collector
    uvm_analysis_port #(reg_file_seq_item) ap;

    // Virtual interface handle
    virtual reg_file_if #(.ADDR_WIDTH(6), .DATA_WIDTH(32)) vif;

    // -------------------------------------------------------------------------
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // -------------------------------------------------------------------------
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap = new("ap", this);
        if (!uvm_config_db #(virtual reg_file_if #(.ADDR_WIDTH(6), .DATA_WIDTH(32)))::get(this, "", "vif", vif))
            `uvm_fatal(get_type_name(), "Cannot get virtual interface from config_db!")
    endfunction

    // -------------------------------------------------------------------------
    task run_phase(uvm_phase phase);
        reg_file_seq_item item;

        // Wait for reset to deassert
        @(posedge vif.rst_n);

        forever begin
            @(vif.monitor_cb);
            collect_transaction(item);
            ap.write(item);
        end
    endtask

    // -------------------------------------------------------------------------
    // Collect one transaction from clocking block
    // -------------------------------------------------------------------------
    task collect_transaction(output reg_file_seq_item item);
        item = reg_file_seq_item::type_id::create("mon_item");

        // Capture input side
        item.waddr_a = vif.monitor_cb.waddr_a_i;
        item.wdata_a = vif.monitor_cb.wdata_a_i;
        item.we_a    = vif.monitor_cb.we_a_i;

        item.waddr_b = vif.monitor_cb.waddr_b_i;
        item.wdata_b = vif.monitor_cb.wdata_b_i;
        item.we_b    = vif.monitor_cb.we_b_i;

        item.raddr_a = vif.monitor_cb.raddr_a_i;
        item.raddr_b = vif.monitor_cb.raddr_b_i;
        item.raddr_c = vif.monitor_cb.raddr_c_i;

        // Capture output side (registered one cycle later for FF-based RF)
        // We read combinatorial outputs – they reflect the address presented
        item.rdata_a = vif.monitor_cb.rdata_a_o;
        item.rdata_b = vif.monitor_cb.rdata_b_o;
        item.rdata_c = vif.monitor_cb.rdata_c_o;

        `uvm_info(get_type_name(),
            $sformatf("Captured: %s", item.convert2string()),
            UVM_HIGH)
    endtask

endclass : reg_file_monitor
