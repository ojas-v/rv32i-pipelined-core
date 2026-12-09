import rv32i_pkg::*;

module tb_alu;
    alu_op_e     alu_op;
    logic [31:0] a, b, result;
    logic        zero;
    int          errors = 0;

    alu dut (.*);

    task automatic chk(alu_op_e op, logic [31:0] a_, b_, exp);
        alu_op = op; a = a_; b = b_; #1;
        if (result !== exp) begin
            $error("%s a=%h b=%h got=%h exp=%h", op.name(), a_, b_, result, exp);
            errors++;
        end
    endtask

    initial begin
        chk(ALU_ADD,  32'd1,        32'd2,        32'd3);
        chk(ALU_ADD,  32'hFFFFFFFF, 32'd1,        32'd0);
        chk(ALU_SUB,  32'd5,        32'd5,        32'd0);
        chk(ALU_SUB,  32'd0,        32'd1,        32'hFFFFFFFF);
        chk(ALU_SLL,  32'd1,        32'd31,       32'h80000000);
        chk(ALU_SLL,  32'd1,        32'd32,       32'd1);          // only b[4:0] used
        chk(ALU_SLT,  32'hFFFFFFFF, 32'd1,        32'd1);          // -1 < 1 signed
        chk(ALU_SLTU, 32'hFFFFFFFF, 32'd1,        32'd0);          // max unsigned
        chk(ALU_SRL,  32'h80000000, 32'd31,       32'd1);
        chk(ALU_SRA,  32'h80000000, 32'd31,       32'hFFFFFFFF);
        chk(ALU_XOR,  32'hF0F0F0F0, 32'hFFFF0000, 32'h0F0FF0F0);
        chk(ALU_OR,   32'hF0F0F0F0, 32'h0F0F0F0F, 32'hFFFFFFFF);
        chk(ALU_AND,  32'hF0F0F0F0, 32'hFFFF0000, 32'hF0F00000);
        chk(ALU_PASSB,32'hDEADBEEF, 32'h12345000, 32'h12345000);

        alu_op = ALU_SUB; a = 32'd7; b = 32'd7; #1;
        if (!zero) begin $error("zero flag not set"); errors++; end

        if (errors == 0) $display("tb_alu: PASS");
        else             $display("tb_alu: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule