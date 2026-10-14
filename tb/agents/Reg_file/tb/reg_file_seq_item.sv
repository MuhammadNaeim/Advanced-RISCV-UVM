// ============================================================================
// File        : reg_file_seq_item.sv
// Author      : Mahmoud Saeed Ghamry
// Email       : mahmoudghamry1999@gmail.com
// Date        : September 29, 2026
// Description : UVM sequence item (transaction) for the register file
// ============================================================================

class reg_file_seq_item extends uvm_sequence_item;

    // -------------------------------------------------------------------------
    // Parameters (match DUT defaults)
    // -------------------------------------------------------------------------
    localparam ADDR_W = 6;  // 6-bit addr: bit[5]=0→int reg, bit[5]=1→FP reg
    localparam DATA_W = 32;

    // -------------------------------------------------------------------------
    // Randomisable fields
    // -------------------------------------------------------------------------

    // Write port A
    rand logic [ADDR_W-1:0] waddr_a;
    rand logic [DATA_W-1:0] wdata_a;
    rand logic               we_a;

    // Write port B
    rand logic [ADDR_W-1:0] waddr_b;
    rand logic [DATA_W-1:0] wdata_b;
    rand logic               we_b;

    // Read ports
    rand logic [ADDR_W-1:0] raddr_a;
    rand logic [ADDR_W-1:0] raddr_b;
    rand logic [ADDR_W-1:0] raddr_c;

    // Observed read data (not randomised – filled in by monitor)
    logic [DATA_W-1:0] rdata_a;
    logic [DATA_W-1:0] rdata_b;
    logic [DATA_W-1:0] rdata_c;

    // -------------------------------------------------------------------------
    // Constraints
    // -------------------------------------------------------------------------

    // Integer registers only: bit[5]=0 ensures address 0..31 (int bank)
    constraint c_int_addr {
        waddr_a[ADDR_W-1] == 1'b0;
        waddr_b[ADDR_W-1] == 1'b0;
        raddr_a[ADDR_W-1] == 1'b0;
        raddr_b[ADDR_W-1] == 1'b0;
        raddr_c[ADDR_W-1] == 1'b0;
    }

    // At least one write most of the time
    constraint c_write_activity {
        (we_a || we_b) dist {1 := 90, 0 := 10};
    }

    // -------------------------------------------------------------------------
    // UVM registration + field macros  (MUST be inside begin/end block)
    // -------------------------------------------------------------------------
    `uvm_object_utils_begin(reg_file_seq_item)
        `uvm_field_int(waddr_a, UVM_ALL_ON)
        `uvm_field_int(wdata_a, UVM_ALL_ON)
        `uvm_field_int(we_a,    UVM_ALL_ON)
        `uvm_field_int(waddr_b, UVM_ALL_ON)
        `uvm_field_int(wdata_b, UVM_ALL_ON)
        `uvm_field_int(we_b,    UVM_ALL_ON)
        `uvm_field_int(raddr_a, UVM_ALL_ON)
        `uvm_field_int(raddr_b, UVM_ALL_ON)
        `uvm_field_int(raddr_c, UVM_ALL_ON)
        `uvm_field_int(rdata_a, UVM_ALL_ON)
        `uvm_field_int(rdata_b, UVM_ALL_ON)
        `uvm_field_int(rdata_c, UVM_ALL_ON)
    `uvm_object_utils_end

    // -------------------------------------------------------------------------
    // Constructor
    // -------------------------------------------------------------------------
    function new(string name = "reg_file_seq_item");
        super.new(name);
    endfunction

    // -------------------------------------------------------------------------
    // Convert to string (for messaging)
    // -------------------------------------------------------------------------
    function string convert2string();
        return $sformatf(
            "| WA[%0d] WD=0x%08h WE=%0b | WB[%0d] WD=0x%08h WE=%0b | RA[%0d]->0x%08h | RB[%0d]->0x%08h | RC[%0d]->0x%08h |",
            waddr_a, wdata_a, we_a,
            waddr_b, wdata_b, we_b,
            raddr_a, rdata_a,
            raddr_b, rdata_b,
            raddr_c, rdata_c
        );
    endfunction

endclass : reg_file_seq_item
