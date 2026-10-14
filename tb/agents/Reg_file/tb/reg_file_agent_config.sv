// ============================================================================
// File        : reg_file_agent_config.sv
// Description : Configuration object for reg_file_agent extending agent_config_base
// ============================================================================

class reg_file_agent_config extends agent_config_base;
    `uvm_object_utils(reg_file_agent_config)

    // Virtual interface handle
    local virtual reg_file_if vif;

    function new (string name = "reg_file_agent_config");
        super.new(name);
        mode = UVM_PASSIVE; // Passive by default in top-level chip env
    endfunction

    // Setter & Getter for virtual interface
    virtual function void set_vif(virtual reg_file_if value);
        if (vif == null)
            vif = value;
        else
            `uvm_fatal("ALGORITHM_ISSUE", "Trying to set the virtual interface more than once")
    endfunction

    virtual function virtual reg_file_if get_vif();
        return vif;
    endfunction

endclass : reg_file_agent_config
