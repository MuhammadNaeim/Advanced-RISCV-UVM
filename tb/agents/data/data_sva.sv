module instruction_sva (data_if.ASSERT intf, input logic rst_n);

    // -------------------------------------------------------------------------
    // Reset
    // -------------------------------------------------------------------------
    always_comb begin
        if(!rst_n)
            ia_out : assert final(intf.instr_req_o == 0);
    end

    property p_reset;
        @(posedge intf.clk) !rst_n |=> (intf.instr_req_o == 0);
    endproperty
    a_reset : assert property (p_reset);
    c_reset : cover  property (p_reset);

    // -------------------------------------------------------------------------
    // Protocol Handshake Assertions
    // -------------------------------------------------------------------------

    // req must remain high until gnt is asserted
    property p_data_req_stability;
        @(posedge intf.clk) disable iff (!rst_n)
        intf.data_req_o && !intf.data_gnt_i |=> intf.data_req_o;
    endproperty
    a_data_req_stability: assert property (p_data_req_stability);
    c_data_req_stability: cover  property (p_data_req_stability);

    // Request must stay stable during ungranted requests
    property p_data_payload_stability;
        @(posedge intf.clk) disable iff (!rst_n)
        intf.data_req_o && !intf.data_gnt_i |=> $stable({data_addr_o, data_we_o, data_be_o, data_wdata_o});
    endproperty
    a_data_payload_stability: assert property (p_data_payload_stability)
        else $error("[SVA] LSU bus payload modified while waiting for intf.data_gnt_i.");

    // 3. Response Guarantee: Every granted request must receive a response[cite: 1]
    property p_data_gnt_to_rvalid;
        @(posedge intf.clk) disable iff (!rst_n)
        intf.data_req_o && intf.data_gnt_i |-> ##[1:$] data_rvalid_i;
    endproperty
    a_data_gnt_to_rvalid: assert property (p_data_gnt_to_rvalid)
        else $error("[SVA] Data request granted without eventual data_rvalid_i.");

    // 4. Response Matching: Outstanding count tracking to prevent unexpected rvalids[cite: 1]
    logic [15:0] data_pending_count;
    always_ff @(posedge intf.clk or negedge rst_n) begin
        if (!rst_n) 
            data_pending_count <= '0;
        else 
            data_pending_count <= data_pending_count + (intf.data_req_o && intf.data_gnt_i) - data_rvalid_i;
    end

    property p_data_no_spurious_rvalid;
        @(posedge intf.clk) disable iff (!rst_n)
        data_rvalid_i |-> (data_pending_count > 0);
    endproperty
    a_data_no_spurious_rvalid: assert property (p_data_no_spurious_rvalid)
        else $error("[SVA] data_rvalid_i asserted without pending read/write transaction.");

    // -------------------------------------------------------------------------
    // Byte Enable & Address Alignment Rules
    // -------------------------------------------------------------------------

    // 5. Valid Byte Enable Mask: Byte enable must be non-zero during active requests[cite: 1]
    property p_data_be_not_zero;
        @(posedge intf.clk) disable iff (!rst_n)
        intf.data_req_o |-> (data_be_o != 4'b0000);
    endproperty
    a_data_be_not_zero: assert property (p_data_be_not_zero)
        else $error("[SVA] intf.data_req_o asserted with empty byte enable mask (data_be_o == 0).");

    // 6. Byte Enable Contiguity: Byte enables must form contiguous bytes[cite: 1]
    property p_data_be_valid_pattern;
        @(posedge intf.clk) disable iff (!rst_n)
        intf.data_req_o |-> data_be_o inside {
            4'b0001, 4'b0010, 4'b0100, 4'b1000, // 1-byte access
            4'b0011, 4'b1100,                 // 2-byte access
            4'b1111                           // 4-byte access
        };
    endproperty
    a_data_be_valid_pattern: assert property (p_data_be_valid_pattern)
        else $error("[SVA] Illegal non-contiguous or unaligned byte enable mask: 4'b%4b", data_be_o);

    // 7. Half-word Alignment Check[cite: 1]
    property p_data_halfword_alignment;
        @(posedge intf.clk) disable iff (!rst_n)
        intf.data_req_o && (data_be_o inside {4'b0011, 4'b1100}) |-> (data_addr_o[0] == 1'b0);
    endproperty
    a_data_halfword_alignment: assert property (p_data_halfword_alignment)
        else $error("[SVA] Misaligned half-word transfer at address: 0x%0h", data_addr_o);

    // 8. Word Alignment Check[cite: 1]
    property p_data_word_alignment;
        @(posedge intf.clk) disable iff (!rst_n)
        intf.data_req_o && (data_be_o == 4'b1111) |-> (data_addr_o[1:0] == 2'b00);
    endproperty
    a_data_word_alignment: assert property (p_data_word_alignment)
        else $error("[SVA] Misaligned word transfer at address: 0x%0h", data_addr_o);

    // 9. Byte Offset Match for 1-byte Transfers[cite: 1]
    property p_data_byte_offset_match;
        @(posedge intf.clk) disable iff (!rst_n)
        intf.data_req_o && (data_be_o == 4'b0001) |-> (data_addr_o[1:0] == 2'b00) ##0
        intf.data_req_o && (data_be_o == 4'b0010) |-> (data_addr_o[1:0] == 2'b01) ##0
        intf.data_req_o && (data_be_o == 4'b0100) |-> (data_addr_o[1:0] == 2'b10) ##0
        intf.data_req_o && (data_be_o == 4'b1000) |-> (data_addr_o[1:0] == 2'b11);
    endproperty
    a_data_byte_offset_match: assert property (p_data_byte_offset_match)
        else $error("[SVA] Byte enable mask does not match lower address bits.");

    // -------------------------------------------------------------------------
    // Signal Validity & Unknown (X/Z) Checks
    // -------------------------------------------------------------------------

    // 10. No Unknowns on LSU Request Control Signals[cite: 1]
    property p_data_no_x_req_control;
        @(posedge intf.clk) disable iff (!rst_n)
        !$isunknown({intf.data_req_o, intf.data_gnt_i, data_rvalid_i});
    endproperty
    a_data_no_x_req_control: assert property (p_data_no_x_req_control)
        else $error("[SVA] Unknown X/Z state on Data interface control signals.");

    // 11. No Unknowns on Active Request Payload[cite: 1]
    property p_data_no_x_write_payload;
        @(posedge intf.clk) disable iff (!rst_n)
        intf.data_req_o |-> !$isunknown({data_addr_o, data_we_o, data_be_o}) &&
                       (data_we_o ? !$isunknown(data_wdata_o) : 1'b1);
    endproperty
    a_data_no_x_write_payload: assert property (p_data_no_x_write_payload)
        else $error("[SVA] X/Z state on data_addr_o, data_we_o, data_be_o, or data_wdata_o during request.");

    // 12. No Unknowns on Read Data Payload[cite: 1]
    property p_data_no_x_rdata;
        @(posedge intf.clk) disable iff (!rst_n)
        data_rvalid_i |-> !$isunknown(data_rdata_i);
    endproperty
    a_data_no_x_rdata: assert property (p_data_no_x_rdata)
        else $error("[SVA] data_rdata_i contains X/Z values during valid response phase.");
endmodule : instruction_sva
