// ============================================================================
// File        : reg_file_driver.sv
// Author      : Mahmoud Saeed Ghamry
// Email       : mahmoudghamry1999@gmail.com
// Date        : September 29, 2026
// Description : UVM Driver for the cv32e40p register file
//               - Pulls sequence items from the sequencer
//               - Drives the DUT interface via clocking block
// ============================================================================

class reg_file_driver extends uvm_driver #(reg_file_seq_item);

    `uvm_component_utils(reg_file_driver)

    // Virtual interface handle
    virtual reg_file_if #(.ADDR_WIDTH(6), .DATA_WIDTH(32)) vif;

    // -------------------------------------------------------------------------
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // -------------------------------------------------------------------------
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual reg_file_if #(.ADDR_WIDTH(6), .DATA_WIDTH(32)))::get(this, "", "vif", vif))
            `uvm_fatal(get_type_name(), "Cannot get virtual interface from config_db!")
    endfunction

    // -------------------------------------------------------------------------
    task run_phase(uvm_phase phase);
        reg_file_seq_item item;

        // Initialise interface outputs to safe defaults
        vif.driver_cb.scan_cg_en_i <= 1'b0;
        vif.driver_cb.raddr_a_i    <= '0;
        vif.driver_cb.raddr_b_i    <= '0;
        vif.driver_cb.raddr_c_i    <= '0;
        vif.driver_cb.waddr_a_i    <= '0;
        vif.driver_cb.wdata_a_i    <= '0;
        vif.driver_cb.we_a_i       <= 1'b0;
        vif.driver_cb.waddr_b_i    <= '0;
        vif.driver_cb.wdata_b_i    <= '0;
        vif.driver_cb.we_b_i       <= 1'b0;

        // Wait until reset is deasserted
        @(posedge vif.rst_n);
        @(vif.driver_cb); // align to clock

        forever begin
            // Fetch next item from sequencer
            seq_item_port.get_next_item(item);
            drive_item(item);
            seq_item_port.item_done();
        end
    endtask

    // -------------------------------------------------------------------------
    // Drive one transaction onto the interface
    // -------------------------------------------------------------------------
    task drive_item(reg_file_seq_item item);
        @(vif.driver_cb);

        vif.driver_cb.raddr_a_i <= item.raddr_a;
        vif.driver_cb.raddr_b_i <= item.raddr_b;
        vif.driver_cb.raddr_c_i <= item.raddr_c;

        vif.driver_cb.waddr_a_i <= item.waddr_a;
        vif.driver_cb.wdata_a_i <= item.wdata_a;
        vif.driver_cb.we_a_i    <= item.we_a;

        vif.driver_cb.waddr_b_i <= item.waddr_b;
        vif.driver_cb.wdata_b_i <= item.wdata_b;
        vif.driver_cb.we_b_i    <= item.we_b;

        `uvm_info(get_type_name(),
            $sformatf("Driving: %s", item.convert2string()),
            UVM_HIGH)
    endtask

endclass : reg_file_driver
