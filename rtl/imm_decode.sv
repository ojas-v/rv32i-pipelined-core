import rv32i_pkg::*;

module imm_decode (
    input  logic [31:0] instr,
    output logic [31:0] imm
);

    always_comb begin
        unique case (instr[6:0])
            OP_LOAD, OP_OPIMM, OP_JALR:
                imm = {{20{instr[31]}}, instr[31:20]};                                   // I
            OP_STORE:
                imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};                      // S
            OP_BRANCH:
                imm = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0}; // B
            OP_LUI, OP_AUIPC:
                imm = {instr[31:12], 12'b0};                                             // U
            OP_JAL:
                imm = {{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0}; // J
            default:
                imm = '0;
        endcase
    end

endmodule