// ============================================================================
// File        : reg_file_env.sv
// Author      : Mahmoud Saeed Ghamry
// Email       : mahmoudghamry1999@gmail.com
// Date        : September 29, 2026
// Description : UVM Environment – top-level UVM component
//               Instantiates: agent, scoreboard, coverage collector
//               Wires up TLM connections
// ============================================================================

class reg_file_env extends uvm_env;

    `uvm_component_utils(reg_file_env)

    reg_file_agent       agent;
    reg_file_scoreboard  scoreboard;
    reg_file_coverage    coverage;

    // -------------------------------------------------------------------------
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // -------------------------------------------------------------------------
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        // To set the agent to PASSIVE mode from the environment, uncomment:
        // uvm_config_db#(uvm_active_passive_enum)::set(this, "agent", "is_active", UVM_PASSIVE);

        agent      = reg_file_agent::type_id::create("agent", this);
        scoreboard = reg_file_scoreboard::type_id::create("scoreboard", this);
        coverage   = reg_file_coverage::type_id::create("coverage", this);
    endfunction

    // -------------------------------------------------------------------------
    function void connect_phase(uvm_phase phase);
        // Monitor -> Scoreboard
        agent.ap.connect(scoreboard.analysis_export);

        // Monitor -> Coverage (uvm_subscriber has its own analysis_export)
        agent.ap.connect(coverage.analysis_export);
    endfunction

endclass : reg_file_env
