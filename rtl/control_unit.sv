
module control_unit
    import rv32i_pkg::*;
(
    input  logic [6:0] opcode,
    input  logic [2:0] funct3,
    input  logic [6:0] funct7,
    output ctrl_t      ctrl
);

    // Validate supported RV32I R-type encodings.
    function automatic logic valid_r_type(
        input logic [2:0] f3,
        input logic [6:0] f7
    );
        case (f3)
            3'b000: return (f7 == 7'b0000000 ||
                            f7 == 7'b0100000);
            3'b001,
            3'b010,
            3'b011,
            3'b100,
            3'b110,
            3'b111: return (f7 == 7'b0000000);
            3'b101: return (f7 == 7'b0000000 ||
                            f7 == 7'b0100000);
            default: return 1'b0;
        endcase
    endfunction

    // Validate supported RV32I OP-IMM encodings.
    function automatic logic valid_i_type(
        input logic [2:0] f3,
        input logic [6:0] f7
    );
        case (f3)
            3'b000,
            3'b010,
            3'b011,
            3'b100,
            3'b110,
            3'b111: return 1'b1;

            3'b001: return (f7 == 7'b0000000);

            3'b101: return (f7 == 7'b0000000 ||
                            f7 == 7'b0100000);

            default: return 1'b0;
        endcase
    endfunction

    // Validate supported load funct3 values.
    function automatic logic valid_load(input logic [2:0] f3);
        case (f3)
            3'b000, 3'b001, 3'b010,
            3'b100, 3'b101: return 1'b1;
            default: return 1'b0;
        endcase
    endfunction

    // Validate supported store funct3 values.
    function automatic logic valid_store(input logic [2:0] f3);
        case (f3)
            3'b000, 3'b001, 3'b010: return 1'b1;
            default: return 1'b0;
        endcase
    endfunction

    // Validate supported branch funct3 values.
    function automatic logic valid_branch(input logic [2:0] f3);
        case (f3)
            3'b000, 3'b001, 3'b100,
            3'b101, 3'b110, 3'b111: return 1'b1;
            default: return 1'b0;
        endcase
    endfunction

    // Decode ALU operation after encoding validation.
    function automatic alu_op_e alu_decode(
        input logic [2:0] f3,
        input logic [6:0] f7,
        input logic       is_rtype
    );
        case (f3)
            3'b000:
                return (is_rtype && f7 == 7'b0100000)
                       ? ALU_SUB : ALU_ADD;

            3'b001: return ALU_SLL;
            3'b010: return ALU_SLT;
            3'b011: return ALU_SLTU;
            3'b100: return ALU_XOR;

            3'b101:
                return (f7 == 7'b0100000)
                       ? ALU_SRA : ALU_SRL;

            3'b110: return ALU_OR;
            3'b111: return ALU_AND;

            default: return ALU_ADD;
        endcase
    endfunction

    always_comb begin

        // Default: invalid instruction behaves as a bubble.
        ctrl = '0;

        case (opcode)

            // R-type arithmetic and logical instructions.
            OP_OP: begin
                if (valid_r_type(funct3, funct7)) begin
                    ctrl.reg_write = 1'b1;
                    ctrl.alu_op = alu_decode(
                        funct3, funct7, 1'b1
                    );
                end
            end

            // I-type arithmetic and logical instructions.
            OP_OPIMM: begin
                if (valid_i_type(funct3, funct7)) begin
                    ctrl.reg_write = 1'b1;
                    ctrl.alu_src_b_imm = 1'b1;
                    ctrl.alu_op = alu_decode(
                        funct3, funct7, 1'b0
                    );
                end
            end

            // Loads: LB, LH, LW, LBU, LHU.
            OP_LOAD: begin
                if (valid_load(funct3)) begin
                    ctrl.reg_write = 1'b1;
                    ctrl.mem_read = 1'b1;
                    ctrl.alu_src_b_imm = 1'b1;
                    ctrl.alu_op = ALU_ADD;
                end
            end

            // Stores: SB, SH, SW.
            OP_STORE: begin
                if (valid_store(funct3)) begin
                    ctrl.mem_write = 1'b1;
                    ctrl.alu_src_b_imm = 1'b1;
                    ctrl.alu_op = ALU_ADD;
                end
            end

            // Conditional branches.
            OP_BRANCH: begin
                if (valid_branch(funct3))
                    ctrl.branch = 1'b1;
            end

            // JAL.
            OP_JAL: begin
                ctrl.reg_write = 1'b1;
                ctrl.jal = 1'b1;
            end

            // JALR: funct3 must be 000.
            OP_JALR: begin
                if (funct3 == 3'b000) begin
                    ctrl.reg_write = 1'b1;
                    ctrl.jalr = 1'b1;
                    ctrl.alu_src_b_imm = 1'b1;
                    ctrl.alu_op = ALU_ADD;
                end
            end

            // LUI.
            OP_LUI: begin
                ctrl.reg_write = 1'b1;
                ctrl.alu_src_b_imm = 1'b1;
                ctrl.alu_op = ALU_PASSB;
            end

            // AUIPC.
            OP_AUIPC: begin
                ctrl.reg_write = 1'b1;
                ctrl.alu_src_a_pc = 1'b1;
                ctrl.alu_src_b_imm = 1'b1;
                ctrl.alu_op = ALU_ADD;
            end

            default: begin
                ctrl = '0;
            end

        endcase
    end

endmodule
