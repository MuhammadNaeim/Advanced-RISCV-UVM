// ============================================================================
// File        : reg_file_tests.sv
// Author      : Mahmoud Saeed Ghamry
// Email       : mahmoudghamry1999@gmail.com
// Date        : September 29, 2026
// Description : UVM Test classes for the register file
//
//   Test hierarchy:
//     reg_file_base_test   – abstract base, builds env, sets vif
//       ├── reg_file_write_read_test   – directed write-read
//       ├── reg_file_r0_test           – R0 immutability
//       ├── reg_file_dual_write_test   – dual-port write priority
//       ├── reg_file_rdw_test          – read-during-write
//       ├── reg_file_random_test       – random stress
//       └── reg_file_full_test         – all scenarios (DEFAULT)
// ============================================================================

// ----------------------------------------------------------------------------
// Base Test
// ----------------------------------------------------------------------------
class reg_file_base_test extends uvm_test;

    `uvm_component_utils(reg_file_base_test)

    reg_file_env env;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = reg_file_env::type_id::create("env", this);
    endfunction

    // End simulation after all objections are dropped
    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        run_test_body(phase);
        #100ns; // small drain time
        phase.drop_objection(this);
    endtask

    // Override in derived tests
    virtual task run_test_body(uvm_phase phase);
    endtask

endclass : reg_file_base_test


// ----------------------------------------------------------------------------
// Test 1: Write-Read All Registers
// ----------------------------------------------------------------------------
class reg_file_write_read_test extends reg_file_base_test;

    `uvm_component_utils(reg_file_write_read_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_test_body(uvm_phase phase);
        reg_file_write_read_seq seq;
        seq = reg_file_write_read_seq::type_id::create("seq");
        `uvm_info(get_type_name(), "Running Write-Read Test", UVM_NONE)
        seq.start(env.agent.sequencer);
    endtask

endclass : reg_file_write_read_test


// ----------------------------------------------------------------------------
// Test 2: R0 Immutability
// ----------------------------------------------------------------------------
class reg_file_r0_test extends reg_file_base_test;

    `uvm_component_utils(reg_file_r0_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_test_body(uvm_phase phase);
        reg_file_r0_immutable_seq seq;
        seq = reg_file_r0_immutable_seq::type_id::create("seq");
        `uvm_info(get_type_name(), "Running R0 Immutability Test", UVM_NONE)
        seq.start(env.agent.sequencer);
    endtask

endclass : reg_file_r0_test


// ----------------------------------------------------------------------------
// Test 3: Dual-Write Port Priority
// ----------------------------------------------------------------------------
class reg_file_dual_write_test extends reg_file_base_test;

    `uvm_component_utils(reg_file_dual_write_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_test_body(uvm_phase phase);
        reg_file_dual_write_prio_seq seq;
        seq = reg_file_dual_write_prio_seq::type_id::create("seq");
        `uvm_info(get_type_name(), "Running Dual-Write Priority Test", UVM_NONE)
        seq.start(env.agent.sequencer);
    endtask

endclass : reg_file_dual_write_test


// ----------------------------------------------------------------------------
// Test 4: Read-During-Write
// ----------------------------------------------------------------------------
class reg_file_rdw_test extends reg_file_base_test;

    `uvm_component_utils(reg_file_rdw_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_test_body(uvm_phase phase);
        reg_file_read_during_write_seq seq;
        seq = reg_file_read_during_write_seq::type_id::create("seq");
        `uvm_info(get_type_name(), "Running Read-During-Write Test", UVM_NONE)
        seq.start(env.agent.sequencer);
    endtask

endclass : reg_file_rdw_test


// ----------------------------------------------------------------------------
// Test 5: Random Stress
// ----------------------------------------------------------------------------
class reg_file_random_test extends reg_file_base_test;

    `uvm_component_utils(reg_file_random_test)

    int unsigned num_txns = 1000;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        void'(uvm_config_db #(int unsigned)::get(this, "", "num_txns", num_txns));
    endfunction

    task run_test_body(uvm_phase phase);
        reg_file_random_seq seq;
        seq = reg_file_random_seq::type_id::create("seq");
        seq.num_transactions = num_txns;
        `uvm_info(get_type_name(),
            $sformatf("Running Random Stress Test (%0d txns)", num_txns), UVM_NONE)
        seq.start(env.agent.sequencer);
    endtask

endclass : reg_file_random_test


// ----------------------------------------------------------------------------
// Test 6: Full Coverage (DEFAULT TEST – runs everything)
// ----------------------------------------------------------------------------
class reg_file_full_test extends reg_file_base_test;

    `uvm_component_utils(reg_file_full_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_test_body(uvm_phase phase);
        reg_file_full_seq seq;
        seq = reg_file_full_seq::type_id::create("seq");
        `uvm_info(get_type_name(), "Running Full Coverage Test", UVM_NONE)
        seq.start(env.agent.sequencer);
    endtask

endclass : reg_file_full_test
