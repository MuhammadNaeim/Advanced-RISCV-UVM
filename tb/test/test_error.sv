class test_error extends test_random;
    `uvm_component_utils(test_error)

    function new(string name = "test_error", uvm_component parent=null);
        super.new(name, parent);
    endfunction : new

    virtual function void build_phase(uvm_phase phase);
        // override
        instruction_seq_item::type_id::set_type_override(instruction_error_item::get_type());
        
        super.build_phase(phase);
    endfunction : build_phase

endclass : test_error