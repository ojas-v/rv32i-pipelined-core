module control_unit
    import rv32i_pkg::*;
(
    input  logic [6:0] opcode,
    input  logic [2:0] funct3,
    input  logic       funct7_5,   // instr[30]
    output ctrl_t      ctrl
);

    // funct7_5 means SUB only for R-type ADD; for OP-IMM it is an imm bit.
    // For shifts (funct3=101) it selects SRA vs SRL in both formats.
    function automatic alu_op_e alu_decode(
        input logic [2:0] f3,
        input logic       f7_5,
        input logic       is_rtype
    );
        case (f3)
            3'b000:  return (is_rtype && f7_5) ? ALU_SUB : ALU_ADD;
            3'b001:  return ALU_SLL;
            3'b010:  return ALU_SLT;
            3'b011:  return ALU_SLTU;
            3'b100:  return ALU_XOR;
            3'b101:  return f7_5 ? ALU_SRA : ALU_SRL;
            3'b110:  return ALU_OR;
            default: return ALU_AND;
        endcase
    endfunction

    always_comb begin
        ctrl = '0;
        case (opcode)
            OP_OP: begin
                ctrl.reg_write = 1'b1;
                ctrl.alu_op    = alu_decode(funct3, funct7_5, 1'b1);
            end
            OP_OPIMM: begin
                ctrl.reg_write     = 1'b1;
                ctrl.alu_src_b_imm = 1'b1;
                ctrl.alu_op        = alu_decode(funct3, funct7_5, 1'b0);
            end
            OP_LOAD: begin
                ctrl.reg_write     = 1'b1;
                ctrl.mem_read      = 1'b1;
                ctrl.alu_src_b_imm = 1'b1;
                ctrl.alu_op        = ALU_ADD;
            end
            OP_STORE: begin
                ctrl.mem_write     = 1'b1;
                ctrl.alu_src_b_imm = 1'b1;
                ctrl.alu_op        = ALU_ADD;
            end
            OP_BRANCH: begin
                ctrl.branch = 1'b1;     // compare done in branch_unit, target by dedicated adder
            end
            OP_JAL: begin
                ctrl.reg_write = 1'b1;
                ctrl.jal       = 1'b1;
            end
            OP_JALR: begin
                ctrl.reg_write     = 1'b1;
                ctrl.jalr          = 1'b1;
                ctrl.alu_src_b_imm = 1'b1;   // ALU computes rs1 + imm = jump target
                ctrl.alu_op        = ALU_ADD;
            end
            OP_LUI: begin
                ctrl.reg_write     = 1'b1;
                ctrl.alu_src_b_imm = 1'b1;
                ctrl.alu_op        = ALU_PASSB;
            end
            OP_AUIPC: begin
                ctrl.reg_write     = 1'b1;
                ctrl.alu_src_a_pc  = 1'b1;
                ctrl.alu_src_b_imm = 1'b1;
                ctrl.alu_op        = ALU_ADD;
            end
            default: ;   // illegal/unknown: behaves as bubble (no CSR/exceptions in scope)
        endcase
    end

endmodule