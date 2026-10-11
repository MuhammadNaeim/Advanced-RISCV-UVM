// ============================================================================
// File        : reg_file_agent.sv
// Author      : Mahmoud Saeed Ghamry
// Email       : mahmoudghamry1999@gmail.com
// Date        : September 29, 2026
// Description : UVM Agent – bundles driver, monitor, and sequencer
//               Configurable as ACTIVE (driver + sequencer + monitor)
//               or PASSIVE (monitor only).
// ============================================================================

class reg_file_agent extends uvm_agent;

    `uvm_component_utils(reg_file_agent)

    // -------------------------------------------------------------------------
    // Components
    // -------------------------------------------------------------------------
    // For a PASSIVE agent:
    //  - Monitor is ALWAYS present to observe bus activity.
    //  - Driver and Sequencer are NOT needed (only needed for ACTIVE agent).
    //
    // [MANUAL PASSIVE METHOD]: If you want to make this agent strictly passive
    // by commenting code, comment out the driver and sequencer declarations below:
    reg_file_driver                        driver;
    uvm_sequencer #(reg_file_seq_item)     sequencer;

    // Monitor and analysis port are present in both ACTIVE and PASSIVE modes
    reg_file_monitor                       monitor;
    uvm_analysis_port #(reg_file_seq_item) ap;

    // -------------------------------------------------------------------------
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // -------------------------------------------------------------------------
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        // Analysis port and Monitor are ALWAYS created (Active & Passive)
        ap      = new("ap", this);
        monitor = reg_file_monitor::type_id::create("monitor", this);

        // ---------------------------------------------------------------------
        // ACTIVE vs PASSIVE configuration:
        //
        // METHOD 1 (Recommended UVM way - Dynamic Configuration):
        //   By default, `is_active` is UVM_ACTIVE.
        //   To configure as PASSIVE from the test or environment, use:
        //     uvm_config_db#(uvm_active_passive_enum)::set(this, "agent", "is_active", UVM_PASSIVE);
        //   Or set it locally here before/after super.build_phase:
        //     is_active = UVM_PASSIVE;
        //
        // METHOD 2 (Manual Commenting):
        //   Comment out the entire `if (get_is_active() == UVM_ACTIVE)` block
        //   (both driver and sequencer creation) to make this agent purely passive.
        // ---------------------------------------------------------------------
        if (get_is_active() == UVM_ACTIVE) begin
            sequencer = uvm_sequencer #(reg_file_seq_item)::type_id::create("sequencer", this);
            driver    = reg_file_driver::type_id::create("driver", this);
        end
    endfunction

    // -------------------------------------------------------------------------
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);

        // ---------------------------------------------------------------------
        // Connect Driver to Sequencer ONLY when ACTIVE
        //
        // [MANUAL PASSIVE METHOD]: If commenting code manually, comment out
        // the `driver.seq_item_port.connect(...)` call below.
        // ---------------------------------------------------------------------
        if (get_is_active() == UVM_ACTIVE) begin
            driver.seq_item_port.connect(sequencer.seq_item_export);
        end

        // Forward monitor's analysis port to agent level (Active & Passive)
        monitor.ap.connect(ap);
    endfunction

endclass : reg_file_agent
