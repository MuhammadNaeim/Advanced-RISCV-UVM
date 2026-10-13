// ============================================================================
// File        : reg_file_agent.sv
// Author      : Mahmoud Saeed Ghamry
// Email       : mahmoudghamry1999@gmail.com
// Date        : September 29, 2026
// Description : UVM Agent – bundles driver, monitor, and sequencer
//               Configurable as ACTIVE (driver + sequencer + monitor)
//               or PASSIVE (monitor only).
// ============================================================================

class reg_file_agent extends agent_base#(reg_file_seq_item);

    `uvm_component_utils(reg_file_agent)

    // -------------------------------------------------------------------------
    // Components
    // -------------------------------------------------------------------------
    reg_file_driver                        driver;
    uvm_sequencer #(reg_file_seq_item)     sequencer;
    reg_file_monitor                       monitor;

    // Configuration
    reg_file_agent_config                  cfg;

    // Analysis port alias for backwards compatibility with standalone tests
    uvm_analysis_port #(reg_file_seq_item) ap;

    // -------------------------------------------------------------------------
    function new(string name = "reg_file_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // -------------------------------------------------------------------------
    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap = mon_ap;

        // Retrieve config object if set (top-level environment standard)
        if (uvm_config_db#(reg_file_agent_config)::get(this, "", "reg_file_cfg", cfg)) begin
            super.cfg = cfg;
            is_active = cfg.get_mode();
        end

        monitor = reg_file_monitor::type_id::create("monitor", this);

        if (get_is_active() == UVM_ACTIVE) begin
            sequencer = uvm_sequencer #(reg_file_seq_item)::type_id::create("sequencer", this);
            driver    = reg_file_driver::type_id::create("driver", this);
        end
    endfunction

    // -------------------------------------------------------------------------
    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);

        if (cfg != null) begin
            monitor.vif = cfg.get_vif();
            if (get_is_active() == UVM_ACTIVE) begin
                driver.vif = cfg.get_vif();
            end
        end

        if (get_is_active() == UVM_ACTIVE) begin
            driver.seq_item_port.connect(sequencer.seq_item_export);
        end

        // Connect monitor to analysis port
        monitor.ap.connect(mon_ap);
    endfunction

    // -------------------------------------------------------------------------
    virtual function void start_of_simulation_phase(uvm_phase phase);
        super.start_of_simulation_phase(phase);
        if (cfg != null) begin
            if (cfg.get_vif() == null)
                `uvm_fatal("ALGORITHM_ISSUE", "The virtual interface is not configured at \"Start of simulation\" phase")
            else
                `uvm_info("reg_file_CONFIG", "The virtual interface is configured at \"Start of simulation\" phase", UVM_DEBUG)
        end
    endfunction

endclass : reg_file_agent
