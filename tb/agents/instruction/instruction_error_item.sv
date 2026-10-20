class instruction_error_item extends instruction_seq_item;
    `uvm_object_utils(instruction_error_item)

    typedef enum bit [2:0] {
        ERR_UNSUPPORTED_OPCODE,
        ERR_INVALID_R_FUNCT7,
        ERR_RESERVED_SHIFT_IMM,
        ERR_INVALID_BRANCH_FUNCT3,
        ERR_INVALID_LOAD_FUNCT3,
        ERR_INVALID_STORE_FUNCT3,
        ERR_INVALID_JALR_FUNCT3
    } illegal_kind_e;

    bit inject_error = 1;

    bit force_kind = 0;
    illegal_kind_e requested_kind = ERR_UNSUPPORTED_OPCODE;

    rand illegal_kind_e illegal_kind;


    // ---------------------------------------------------------
    // Fields used to generate malformed encodings
    // ---------------------------------------------------------

    rand bit [6:0] illegal_opcode;
    rand bit [6:0] illegal_funct7;
    rand bit [2:0] illegal_funct3;


    // ---------------------------------------------------------
    // Constructor
    // ---------------------------------------------------------
    function new(string name = "instruction_error_item");
        super.new(name);
    endfunction

    function automatic bit is_supported_opcode(
        input bit [6:0] candidate
    );

        return (
            candidate == get_opcode(ADD)   ||
            candidate == get_opcode(ADDI)  ||
            candidate == get_opcode(LB)    ||
            candidate == get_opcode(SB)    ||
            candidate == get_opcode(BEQ)   ||
            candidate == get_opcode(JAL)   ||
            candidate == get_opcode(JALR)  ||
            candidate == get_opcode(LUI)   ||
            candidate == get_opcode(AUIPC)
        );

    endfunction

    // ---------------------------------------------------------
    // Constraints
    // ---------------------------------------------------------
    constraint error_kind_c {
        if (inject_error) {
            if (force_kind) {
                illegal_kind == requested_kind;
            }
            else {
                illegal_kind dist {
                    ERR_UNSUPPORTED_OPCODE   := 1,
                    ERR_INVALID_R_FUNCT7     := 1,
                    ERR_RESERVED_SHIFT_IMM   := 1,
                    ERR_INVALID_BRANCH_FUNCT3 := 1,
                    ERR_INVALID_LOAD_FUNCT3  := 1,
                    ERR_INVALID_STORE_FUNCT3 := 1,
                    ERR_INVALID_JALR_FUNCT3  := 1
                };
            }
        }
    }

    constraint error_instruction_c {

        if (inject_error) {

            if (illegal_kind == ERR_INVALID_R_FUNCT7) {
                group inside {ALU_R, MULDIV};
                op inside {
                    ADD, SUB, SLL, SLT, SLTU,
                    XOR, SRL, SRA, OR, AND,
                    MUL, MULH, MULHSU, MULHU,
                    DIV, DIVU, REM, REMU
                };
            }

            if (illegal_kind == ERR_RESERVED_SHIFT_IMM) {
                group == SHIFT;
                op inside {SLLI, SRLI, SRAI};
            }

            if (illegal_kind == ERR_INVALID_BRANCH_FUNCT3) {
                group == BRANCH;
                op inside {BEQ, BNE, BLT, BGE, BLTU, BGEU};
            }

            if (illegal_kind == ERR_INVALID_LOAD_FUNCT3) {
                group == LOAD;
                op inside {LB, LH, LW, LBU, LHU};
            }

            if (illegal_kind == ERR_INVALID_STORE_FUNCT3) {
                group == STORE;
                op inside {SB, SH, SW};
            }

            if (illegal_kind == ERR_INVALID_JALR_FUNCT3) {
                group == JUMP;
                op == JALR;
            }
        }
    }

    constraint illegal_opcode_c {

        if (inject_error &&
            illegal_kind == ERR_UNSUPPORTED_OPCODE) {
            !is_supported_opcode(illegal_opcode);
        }
    }

    constraint illegal_r_funct7_c {
        if (inject_error &&
            illegal_kind == ERR_INVALID_R_FUNCT7) {

            illegal_funct7 != get_funct7(ADD);
            illegal_funct7 != get_funct7(SUB);
            illegal_funct7 != get_funct7(SLL);
            illegal_funct7 != get_funct7(SLT);
            illegal_funct7 != get_funct7(SLTU);
            illegal_funct7 != get_funct7(XOR);
            illegal_funct7 != get_funct7(SRL);
            illegal_funct7 != get_funct7(SRA);
            illegal_funct7 != get_funct7(OR);
            illegal_funct7 != get_funct7(AND);

            illegal_funct7 != get_funct7(MUL);
            illegal_funct7 != get_funct7(MULH);
            illegal_funct7 != get_funct7(MULHSU);
            illegal_funct7 != get_funct7(MULHU);
            illegal_funct7 != get_funct7(DIV);
            illegal_funct7 != get_funct7(DIVU);
            illegal_funct7 != get_funct7(REM);
            illegal_funct7 != get_funct7(REMU);
        }
    }

    constraint illegal_shift_imm_c {
        if (inject_error &&
            illegal_kind == ERR_RESERVED_SHIFT_IMM) {

            illegal_funct7 != get_funct7(SLLI);
            illegal_funct7 != get_funct7(SRLI);
            illegal_funct7 != get_funct7(SRAI);
        }
    }

    constraint illegal_branch_funct3_c {
        if (inject_error &&
            illegal_kind == ERR_INVALID_BRANCH_FUNCT3) {

            illegal_funct3 != get_funct3(BEQ);
            illegal_funct3 != get_funct3(BNE);
            illegal_funct3 != get_funct3(BLT);
            illegal_funct3 != get_funct3(BGE);
            illegal_funct3 != get_funct3(BLTU);
            illegal_funct3 != get_funct3(BGEU);
        }
    }

    constraint illegal_load_funct3_c {
        if (inject_error &&
            illegal_kind == ERR_INVALID_LOAD_FUNCT3) {

            illegal_funct3 != get_funct3(LB);
            illegal_funct3 != get_funct3(LH);
            illegal_funct3 != get_funct3(LW);
            illegal_funct3 != get_funct3(LBU);
            illegal_funct3 != get_funct3(LHU);
        }
    }

    constraint illegal_store_funct3_c {
        if (inject_error &&
            illegal_kind == ERR_INVALID_STORE_FUNCT3) {

            illegal_funct3 != get_funct3(SB);
            illegal_funct3 != get_funct3(SH);
            illegal_funct3 != get_funct3(SW);
        }
    }

    constraint illegal_jalr_funct3_c {
        if (inject_error &&
            illegal_kind == ERR_INVALID_JALR_FUNCT3) {

            illegal_funct3 != get_funct3(JALR);
        }
    }

    function void post_randomize();
        super.post_randomize();

        if (!inject_error)
            return;

        case (illegal_kind)
            ERR_UNSUPPORTED_OPCODE: begin
                data.raw[6:0] = illegal_opcode;
            end
            ERR_INVALID_R_FUNCT7: begin
                data.raw[31:25] = illegal_funct7;
            end
            ERR_RESERVED_SHIFT_IMM: begin
                data.raw[31:25] = illegal_funct7;
            end
            ERR_INVALID_BRANCH_FUNCT3,
            ERR_INVALID_LOAD_FUNCT3,
            ERR_INVALID_STORE_FUNCT3,
            ERR_INVALID_JALR_FUNCT3: begin
                data.raw[14:12] = illegal_funct3;
            end
            default: begin
                `uvm_error("ERR_ITEM",
                    "Unsupported illegal instruction category")
            end
        endcase
        
    endfunction

endclass