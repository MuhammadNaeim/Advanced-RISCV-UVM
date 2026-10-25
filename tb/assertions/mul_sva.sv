`ifndef MUL_PROP
`define MUL_PROP(NAME, EXPR, MSG) \
    property p_``NAME; \
        @(posedge intf.clk) disable iff (!rst_n) EXPR; \
    endproperty \
    a_``NAME: assert property (p_``NAME) \
        else $error("MUL_SVA %s", MSG); \
    c_``NAME: cover property (p_``NAME);
`endif

module mul_sva (alu_mul_if.ASSERT intf, input logic rst_n); 
    import shared_pkg::*;

    logic [31:0] ex_instr;
    logic        ex_instr_valid;

    always_ff @(posedge intf.clk or negedge rst_n) begin
        if (!rst_n) begin
            ex_instr       <= 32'h0;
            ex_instr_valid <= 1'b0;
        end else begin
            if (intf.id_valid) begin
                ex_instr       <= intf.id_instr;
                ex_instr_valid <= 1'b1;
            end else if (intf.ex_valid) begin
                ex_instr_valid <= 1'b0;
            end
        end
    end

    instr_e ex_op;
    assign ex_op = decode_instr(ex_instr);

    wire is_mul_op = ex_instr_valid && (ex_op inside {MUL, MULH, MULHSU, MULHU});
    wire is_mulh_op = ex_instr_valid && (ex_op inside {MULH, MULHSU, MULHU});
    wire is_div_op = ex_instr_valid && (ex_op inside {DIV, DIVU, REM, REMU});

`ifndef DISABLE_SVA
    // Control signals must never be X/Z out of reset
    `MUL_PROP(ctrl_known,
              !$isunknown({intf.ex_valid, intf.ex_mult_en, intf.ex_alu_en, intf.ex_wb_we}),
              "Control signals (ex_valid, ex_mult_en, ex_alu_en, ex_wb_we) contain X or Z")

    // Multiplier unit and ALU unit cannot be active simultaneously in EX
    `MUL_PROP(mul_alu_mutex,
              !(intf.ex_mult_en && intf.ex_alu_en),
              "Both ex_mult_en and ex_alu_en are asserted simultaneously")

    // MUL result written back must not be X or Z
    `MUL_PROP(mul_result_known,
              (intf.ex_valid && intf.ex_mult_en && intf.ex_wb_we) |-> !$isunknown(intf.ex_wb_wdata),
              "MUL result written back is X or Z")

    // MUL operands and writeback address must be known and write-enable asserted on completion
    `MUL_PROP(mul_operands_and_wb_valid,
              (intf.ex_valid && intf.ex_mult_en) |-> (intf.ex_wb_we && !$isunknown({intf.ex_mult_operand_a, intf.ex_mult_operand_b, intf.ex_wb_waddr})),
              "MUL operands or writeback signals invalid upon completion")

    // Multiplication by zero must produce zero result
    `MUL_PROP(mul_by_zero,
              (intf.ex_valid && intf.ex_mult_en && is_mul_op &&
               (intf.ex_mult_operand_a == 32'h0 || intf.ex_mult_operand_b == 32'h0)) |-> (intf.ex_wb_wdata == 32'h0),
              "Multiplication by zero did not produce 0")

    // DIV/REM result, operands, and writeback signals must be valid on completion
    `MUL_PROP(div_rem_result_known,
              (intf.ex_valid && intf.ex_alu_en && is_div_op) |-> (intf.ex_wb_we && !$isunknown({intf.ex_alu_operand_a, intf.ex_alu_operand_b, intf.ex_wb_waddr, intf.ex_wb_wdata})),
              "DIV/REM operands or writeback result is X or Z")

    // RISC-V Spec: Division by zero (DIV / DIVU) must return all ones (0xFFFF_FFFF)
    `MUL_PROP(div_by_zero,
              (intf.ex_valid && intf.ex_alu_en && ex_instr_valid && (ex_op inside {DIV, DIVU}) &&
               (intf.ex_alu_operand_a == 32'h0)) |-> (intf.ex_wb_wdata == 32'hFFFF_FFFF),
              "Division by zero did not return 0xFFFFFFFF per RISC-V spec")

    // RISC-V Spec: Remainder by zero (REM / REMU) must return the dividend (rs1 = ex_alu_operand_b)
    `MUL_PROP(rem_by_zero,
              (intf.ex_valid && intf.ex_alu_en && ex_instr_valid && (ex_op inside {REM, REMU}) &&
               (intf.ex_alu_operand_a == 32'h0)) |-> (intf.ex_wb_wdata == intf.ex_alu_operand_b),
              "Remainder by zero did not return dividend (rs1) per RISC-V spec")

    // No spurious EX write-back during multicycle MULH/MULHSU/MULHU stall window
    `MUL_PROP(no_spurious_wb_during_mulh_stall,
              (is_mulh_op && intf.ex_mult_en && !intf.ex_valid) |-> !(intf.ex_valid && intf.ex_wb_we),
              "Spurious writeback occurred during MULH/MULHSU/MULHU stall window")

    //  MULH/MULHSU/MULHU stalls EX for 4 cycles and completes on the 5th cycle
    `MUL_PROP(mulh_5cycle_stall,
              ($rose(is_mulh_op && intf.ex_mult_en)) |-> ((!intf.ex_valid)[*4] ##1 (intf.ex_valid && intf.ex_wb_we)),
              "MULH/MULHSU/MULHU did not stall EX for 4 cycles and complete on the 5th cycle")

    `MUL_PROP(div_latency_range,
              ($rose(is_div_op && intf.ex_alu_en)) |-> ((!intf.ex_valid)[*2:34] ##1 (intf.ex_valid && intf.ex_wb_we)),
              "DIV/DIVU/REM/REMU latency was not within 3..35 cycles")
`endif 

endmodule : mul_sva
