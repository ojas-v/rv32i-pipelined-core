
`timescale 1ns / 1ps

import rv32i_pkg::*;

module tb_imm_decode;

    logic [31:0] instr;
    logic [31:0] imm;
    int errors = 0;

    imm_decode dut (
        .instr(instr),
        .imm(imm)
    );

    task automatic chk(
        input logic [31:0] instruction,
        input logic [31:0] expected,
        input string test_name
    );
        instr = instruction;
        #1;

        if (imm !== expected) begin
            $error("%s: instr=%h got=%h expected=%h",
                   test_name, instruction, imm, expected);
            errors++;
        end
    endtask

    initial begin
        // I-type: ADDI with immediate -1
        chk(
            {12'hFFF, 5'd1, 3'b000, 5'd2, OP_OPIMM},
            32'hFFFFFFFF,
            "I-type negative"
        );

        // S-type: SW with immediate -4
        chk(
            {7'b1111111, 5'd3, 3'b010, 5'd1, 5'b11100, OP_STORE},
            32'hFFFFFFFC,
            "S-type negative"
        );

        // B-type: BEQ with immediate -2
        chk(
            {1'b1, 6'b111111, 5'd2, 5'd1,
             3'b000, 4'b1111, 1'b1, OP_BRANCH},
            32'hFFFFFFFE,
            "B-type negative"
        );

        // U-type: LUI with immediate 0xABCDE000
        chk(
            {20'hABCDE, 5'd5, OP_LUI},
            32'hABCDE000,
            "U-type LUI"
        );

        // J-type: JAL with immediate -2
        chk(
            {1'b1, 8'hFF, 1'b1, 10'h3FF, 5'd1, OP_JAL},
            32'hFFFFFFFE,
            "J-type negative"
        );

        // Unsupported opcode should produce zero
        chk(
            32'h0000007F,
            32'h00000000,
            "Unsupported opcode"
        );

        if (errors == 0)
            $display("tb_imm_decode: PASS");
        else
            $display("tb_imm_decode: FAIL (%0d errors)", errors);

        $finish;
    end

endmodule
