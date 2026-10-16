// ============================================================================
// File        : reg_file_sequences.sv
// Author      : Mahmoud Saeed Ghamry
// Email       : mahmoudghamry1999@gmail.com
// Date        : September 29, 2026
// Description : All UVM sequences for the register file verification
//
//   FIXES applied:
//     1. ADDR_W changed from 5 to 6  (DUT uses raddr[5] to select int/FP bank,
//        so ADDR_WIDTH must be 6; with ADDR_W=5, raddr_a_i[5] is out-of-bounds
//        and returns X, poisoning all read outputs)
//     2. Removed illegal logic'(i[ADDR_W-1:0]) cast which extracted only bit[0]
//        of the loop counter.  Direct truncation i[ADDR_W-1:0] is correct.
//     3. R0 literal constants widened to 6-bit (6'b0)
// ============================================================================

// ----------------------------------------------------------------------------
// Base sequence
// ----------------------------------------------------------------------------
class reg_file_base_seq extends uvm_sequence #(reg_file_seq_item);

    `uvm_object_utils(reg_file_base_seq)

    localparam ADDR_W   = 6;  // must match ADDR_WIDTH in tb_top (6 for 32 int regs)
    localparam DATA_W   = 32;

    function new(string name = "reg_file_base_seq");
        super.new(name);
    endfunction

    // Helper: build and send one transaction
    task send_item(
        input logic [ADDR_W-1:0] waddr_a, logic [DATA_W-1:0] wdata_a, logic we_a,
        input logic [ADDR_W-1:0] waddr_b, logic [DATA_W-1:0] wdata_b, logic we_b,
        input logic [ADDR_W-1:0] raddr_a,
        input logic [ADDR_W-1:0] raddr_b,
        input logic [ADDR_W-1:0] raddr_c
    );
        reg_file_seq_item item;
        item = reg_file_seq_item::type_id::create("item");
        start_item(item);
        item.waddr_a = waddr_a;  item.wdata_a = wdata_a;  item.we_a = we_a;
        item.waddr_b = waddr_b;  item.wdata_b = wdata_b;  item.we_b = we_b;
        item.raddr_a = raddr_a;
        item.raddr_b = raddr_b;
        item.raddr_c = raddr_c;
        finish_item(item);
    endtask

endclass : reg_file_base_seq


// ----------------------------------------------------------------------------
// 1. Reset Sequence – idle cycles after reset
// ----------------------------------------------------------------------------
class reg_file_reset_seq extends reg_file_base_seq;

    `uvm_object_utils(reg_file_reset_seq)

    function new(string name = "reg_file_reset_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info(get_type_name(), "Driving idle cycles after reset", UVM_MEDIUM)
        repeat(5) begin
            send_item('0, '0, 1'b0,
                      '0, '0, 1'b0,
                      '0, '0, '0);
        end
    endtask

endclass : reg_file_reset_seq


// ----------------------------------------------------------------------------
// 2. Write-then-Read All Registers
//    NUM_INT_REGS = 2^(ADDR_W-1) = 2^5 = 32 (with ADDR_W=6)
// ----------------------------------------------------------------------------
class reg_file_write_read_seq extends reg_file_base_seq;

    `uvm_object_utils(reg_file_write_read_seq)

    localparam NUM_INT_REGS = 2 ** (ADDR_W - 1); // 32

    function new(string name = "reg_file_write_read_seq");
        super.new(name);
    endfunction

    task body();
        logic [DATA_W-1:0] expected_val;
        logic [ADDR_W-1:0] addr;
        `uvm_info(get_type_name(), "Starting write-read all registers sequence", UVM_MEDIUM)

        // ---- Write Phase: write unique values to R1..R31 via Port A ----
        for (int i = 1; i < NUM_INT_REGS; i++) begin
            expected_val = 32'hDEAD_0000 | i;
            addr = i[ADDR_W-1:0];          // FIX: direct truncation, not logic'()
            send_item(
                addr, expected_val, 1'b1,  // WA: write R(i)
                '0,   '0,          1'b0,  // WB: disabled
                addr,                      // RA: read same register
                '0,
                '0
            );
        end

        // ---- Read Phase: read back all registers ----
        for (int i = 0; i < NUM_INT_REGS; i++) begin
            addr = i[ADDR_W-1:0];
            send_item(
                '0, '0, 1'b0,
                '0, '0, 1'b0,
                addr, addr, addr
            );
        end

        `uvm_info(get_type_name(), "Write-read all registers sequence done", UVM_MEDIUM)
    endtask

endclass : reg_file_write_read_seq


// ----------------------------------------------------------------------------
// 3. R0 Immutability – verify R0 always returns 0
// ----------------------------------------------------------------------------
class reg_file_r0_immutable_seq extends reg_file_base_seq;

    `uvm_object_utils(reg_file_r0_immutable_seq)

    function new(string name = "reg_file_r0_immutable_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info(get_type_name(), "Testing R0 immutability", UVM_MEDIUM)

        repeat(10) begin
            send_item(
                6'b000000, 32'hFFFF_FFFF, 1'b1,   // WA -> R0
                6'b000000, 32'hAAAA_AAAA, 1'b1,   // WB -> R0
                6'b000000,                         // Read R0
                6'b000000,
                6'b000000
            );
        end

        `uvm_info(get_type_name(), "R0 immutability sequence done", UVM_MEDIUM)
    endtask

endclass : reg_file_r0_immutable_seq


// ----------------------------------------------------------------------------
// 4. Dual-Write Priority – W2 (port B) beats W1 (port A) on same address
// ----------------------------------------------------------------------------
class reg_file_dual_write_prio_seq extends reg_file_base_seq;

    `uvm_object_utils(reg_file_dual_write_prio_seq)

    localparam NUM_INT_REGS = 2 ** (ADDR_W - 1); // 32

    function new(string name = "reg_file_dual_write_prio_seq");
        super.new(name);
    endfunction

    task body();
        logic [ADDR_W-1:0] addr;
        `uvm_info(get_type_name(), "Testing dual-write priority (W2 > W1)", UVM_MEDIUM)

        for (int i = 1; i < NUM_INT_REGS; i++) begin
            addr = i[ADDR_W-1:0];          // FIX: direct truncation
            // Both ports write same address – WB should win
            send_item(
                addr, 32'hAAAA_AAAA, 1'b1,   // WA: loser
                addr, 32'hBBBB_BBBB, 1'b1,   // WB: winner
                addr, '0, '0
            );
            // Read back next cycle
            send_item(
                '0, '0, 1'b0,
                '0, '0, 1'b0,
                addr, '0, '0
            );
        end

        `uvm_info(get_type_name(), "Dual-write priority sequence done", UVM_MEDIUM)
    endtask

endclass : reg_file_dual_write_prio_seq


// ----------------------------------------------------------------------------
// 5. Read-During-Write – read same address that is being written
// ----------------------------------------------------------------------------
class reg_file_read_during_write_seq extends reg_file_base_seq;

    `uvm_object_utils(reg_file_read_during_write_seq)

    localparam NUM_INT_REGS = 2 ** (ADDR_W - 1); // 32

    function new(string name = "reg_file_read_during_write_seq");
        super.new(name);
    endfunction

    task body();
        logic [ADDR_W-1:0] addr;
        `uvm_info(get_type_name(), "Testing read-during-write", UVM_MEDIUM)

        for (int i = 1; i < NUM_INT_REGS; i++) begin
            addr = i[ADDR_W-1:0];          // FIX: direct truncation
            send_item(
                addr, 32'hCAFE_0000 | i, 1'b1,  // WA
                '0,   '0,                 1'b0,  // WB disabled
                addr, '0, '0                     // read same addr simultaneously
            );
        end

        `uvm_info(get_type_name(), "Read-during-write sequence done", UVM_MEDIUM)
    endtask

endclass : reg_file_read_during_write_seq


// ----------------------------------------------------------------------------
// 6. Random Stress Sequence
// ----------------------------------------------------------------------------
class reg_file_random_seq extends reg_file_base_seq;

    `uvm_object_utils(reg_file_random_seq)

    int unsigned num_transactions = 500;

    function new(string name = "reg_file_random_seq");
        super.new(name);
    endfunction

    task body();
        reg_file_seq_item item;
        `uvm_info(get_type_name(),
            $sformatf("Starting random stress (%0d txns)", num_transactions), UVM_MEDIUM)

        repeat(num_transactions) begin
            item = reg_file_seq_item::type_id::create("item");
            start_item(item);
            if (!item.randomize())
                `uvm_fatal(get_type_name(), "Randomization failed!")
            finish_item(item);
        end

        `uvm_info(get_type_name(), "Random stress sequence done", UVM_MEDIUM)
    endtask

endclass : reg_file_random_seq


// ----------------------------------------------------------------------------
// 7. Targeted Corner Cases Sequence for 100% Functional Coverage
// ----------------------------------------------------------------------------
class reg_file_corner_cases_seq extends reg_file_base_seq;

    `uvm_object_utils(reg_file_corner_cases_seq)

    function new(string name = "reg_file_corner_cases_seq");
        super.new(name);
    endfunction

    task body();
        // Declarations MUST precede any executable statements
        logic [31:0] test_datas[8] = '{
            32'h0000_0000, 32'hFFFF_FFFF, 32'h0000_0001, 32'h0000_0002,
            32'h0000_0004, 32'h0000_0008, 32'h8000_0000, 32'h1234_5678
        };
        logic [5:0] test_addrs[3] = '{6'd0, 6'd15, 6'd31};

        `uvm_info(get_type_name(), "Starting 100% Coverage Corner Cases Sequence", UVM_MEDIUM)

        // ---- Hit Port A write data, write address, and cross bins ----
        foreach (test_addrs[a]) begin
            foreach (test_datas[d]) begin
                send_item(test_addrs[a], test_datas[d], 1'b1,
                          6'd0, 32'h0, 1'b0,
                          test_addrs[a], 6'd0, 6'd0);
            end
        end

        // ---- Hit Port B write data, write address, and cross bins ----
        foreach (test_addrs[b]) begin
            foreach (test_datas[d]) begin
                send_item(6'd0, 32'h0, 1'b0,
                          test_addrs[b], test_datas[d], 1'b1,
                          6'd0, test_addrs[b], 6'd0);
            end
        end

        // ---- Hit disabled write enable cross bins (we_a=0, waddr_a in r0, r1_r30, r31) ----
        foreach (test_addrs[a]) begin
            send_item(test_addrs[a], 32'h0, 1'b0,
                      test_addrs[a], 32'h0, 1'b0,
                      test_addrs[a], test_addrs[a], test_addrs[a]);
        end

        // ---- Hit Read Addresses (r0, r1_r30, r31) for Port A, B, C ----
        foreach (test_addrs[r]) begin
            send_item(6'd0, 32'h0, 1'b0,
                      6'd0, 32'h0, 1'b0,
                      test_addrs[r], test_addrs[r], test_addrs[r]);
        end

        // ---- Hit Dual Write Scenarios ----
        // 1. both_we = 2'b11, same_addr = 0 (different addresses)
        send_item(6'd10, 32'h1111_1111, 1'b1,
                  6'd20, 32'h2222_2222, 1'b1,
                  6'd10, 6'd20, 6'd0);

        // 2. both_we = 2'b11, same_addr = 1 (same address)
        send_item(6'd15, 32'h3333_3333, 1'b1,
                  6'd15, 32'h4444_4444, 1'b1,
                  6'd15, 6'd15, 6'd15);

        // ---- Hit Read-During-Write for Port A, B, C ----
        // rdw_a
        send_item(6'd5, 32'h5555_5555, 1'b1,
                  6'd0, 32'h0, 1'b0,
                  6'd5, 6'd0, 6'd0);

        // rdw_b
        send_item(6'd0, 32'h0, 1'b0,
                  6'd6, 32'h6666_6666, 1'b1,
                  6'd0, 6'd6, 6'd0);

        // rdw_c (via Port A & Port B)
        send_item(6'd7, 32'h7777_7777, 1'b1,
                  6'd0, 32'h0, 1'b0,
                  6'd0, 6'd0, 6'd7);

        send_item(6'd0, 32'h0, 1'b0,
                  6'd8, 32'h8888_8888, 1'b1,
                  6'd0, 6'd0, 6'd8);

        `uvm_info(get_type_name(), "100% Coverage Corner Cases Sequence completed", UVM_MEDIUM)
    endtask

endclass : reg_file_corner_cases_seq


// ----------------------------------------------------------------------------
// 8. Full Coverage Sequence – runs all directed sequences in order
// ----------------------------------------------------------------------------
class reg_file_full_seq extends reg_file_base_seq;

    `uvm_object_utils(reg_file_full_seq)

    function new(string name = "reg_file_full_seq");
        super.new(name);
    endfunction

    task body();
        reg_file_reset_seq             rst_seq;
        reg_file_write_read_seq        wr_seq;
        reg_file_r0_immutable_seq      r0_seq;
        reg_file_dual_write_prio_seq   dw_seq;
        reg_file_read_during_write_seq rdw_seq;
        reg_file_corner_cases_seq      corner_seq;
        reg_file_random_seq            rand_seq;

        `uvm_info(get_type_name(), "=== Starting FULL Sequence ===", UVM_LOW)

        rst_seq    = reg_file_reset_seq::type_id::create("rst_seq");
        wr_seq     = reg_file_write_read_seq::type_id::create("wr_seq");
        r0_seq     = reg_file_r0_immutable_seq::type_id::create("r0_seq");
        dw_seq     = reg_file_dual_write_prio_seq::type_id::create("dw_seq");
        rdw_seq    = reg_file_read_during_write_seq::type_id::create("rdw_seq");
        corner_seq = reg_file_corner_cases_seq::type_id::create("corner_seq");
        rand_seq   = reg_file_random_seq::type_id::create("rand_seq");

        rst_seq.start(m_sequencer);
        wr_seq.start(m_sequencer);
        r0_seq.start(m_sequencer);
        dw_seq.start(m_sequencer);
        rdw_seq.start(m_sequencer);
        corner_seq.start(m_sequencer);
        rand_seq.start(m_sequencer);

        `uvm_info(get_type_name(), "=== FULL Sequence Complete ===", UVM_LOW)
    endtask

endclass : reg_file_full_seq
