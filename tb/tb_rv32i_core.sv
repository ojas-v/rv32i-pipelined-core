
`timescale 1ns / 1ps

module tb_rv32i_core;
    import rv32i_pkg::*;

    logic clk = 0;
    logic rst = 1;
    logic [31:0] debug_pc;
    logic debug_wb_we;
    logic [4:0] debug_wb_rd;
    logic [31:0] debug_wb_data;

    int errors = 0;
    int n = 0;

    rv32i_core dut (
        .clk(clk),
        .rst(rst),
        .debug_pc(debug_pc),
        .debug_wb_we(debug_wb_we),
        .debug_wb_rd(debug_wb_rd),
        .debug_wb_data(debug_wb_data)
    );

    always #5 clk = ~clk;

    // ---------- Instruction encoders ----------

    function automatic logic [31:0] enc_r(
        input logic [6:0] f7,
        input logic [4:0] rs2,
        input logic [4:0] rs1,
        input logic [2:0] f3,
        input logic [4:0] rd
    );
        return {f7, rs2, rs1, f3, rd, OP_OP};
    endfunction

    function automatic logic [31:0] enc_i(
        input logic [11:0] imm,
        input logic [4:0] rs1,
        input logic [2:0] f3,
        input logic [4:0] rd,
        input logic [6:0] op
    );
        return {imm, rs1, f3, rd, op};
    endfunction

    function automatic logic [31:0] enc_s(
        input logic [11:0] imm,
        input logic [4:0] rs2,
        input logic [4:0] rs1,
        input logic [2:0] f3
    );
        return {imm[11:5], rs2, rs1, f3, imm[4:0], OP_STORE};
    endfunction

    function automatic logic [31:0] enc_b(
        input logic [12:0] imm,
        input logic [4:0] rs2,
        input logic [4:0] rs1,
        input logic [2:0] f3
    );
        return {imm[12], imm[10:5], rs2, rs1,
                f3, imm[4:1], imm[11], OP_BRANCH};
    endfunction

    function automatic logic [31:0] enc_u(
        input logic [19:0] imm20,
        input logic [4:0] rd,
        input logic [6:0] op
    );
        return {imm20, rd, op};
    endfunction

    function automatic logic [31:0] enc_j(
        input logic [20:0] imm,
        input logic [4:0] rd
    );
        return {imm[20], imm[10:1], imm[11],
                imm[19:12], rd, OP_JAL};
    endfunction

    // ---------- Program loading ----------

    task emit(input logic [31:0] w);
        if (n >= 1024)
            $fatal(1, "Instruction memory overflow");

        dut.u_imem.mem[n] = w;
        n++;
    endtask

    // ---------- Checking tasks ----------

    task automatic chk_reg(
        input int idx,
        input logic [31:0] exp
    );
        logic [31:0] got;

        got = dut.u_decode.u_regfile.rf[idx];

        if (got !== exp) begin
            $error("Register x%0d: got=%h expected=%h",
                   idx, got, exp);
            errors++;
        end
    endtask

    task automatic chk_mem(
        input int widx,
        input logic [31:0] exp
    );
        logic [31:0] got;

        got = dut.u_dmem.mem[widx];

        if (got !== exp) begin
            $error("Memory[%0d]: got=%h expected=%h",
                   widx, got, exp);
            errors++;
        end
    endtask

    // ---------- Main test ----------

    initial begin

        // Allow instruction memory initialization to finish.
        #1;

        // ---------------- Program ----------------

        emit(enc_i(12'd5,  5'd0, 3'b000, 5'd1, OP_OPIMM)); 
        // 0: addi x1,x0,5

        emit(enc_i(12'd10, 5'd0, 3'b000, 5'd2, OP_OPIMM));
        // 1: addi x2,x0,10

        emit(enc_r(7'b0000000, 5'd2, 5'd1, 3'b000, 5'd3));
        // 2: add x3,x1,x2

        emit(enc_r(7'b0100000, 5'd1, 5'd3, 3'b000, 5'd4));
        // 3: sub x4,x3,x1

        emit(enc_s(12'd0, 5'd4, 5'd0, 3'b010));
        // 4: sw x4,0(x0)

        emit(enc_i(12'd0, 5'd0, 3'b010, 5'd5, OP_LOAD));
        // 5: lw x5,0(x0)

        emit(enc_r(7'b0000000, 5'd1, 5'd5, 3'b000, 5'd6));
        // 6: add x6,x5,x1 (load-use hazard)

        emit(enc_b(13'd8, 5'd6, 5'd3, 3'b000));
        // 7: beq x3,x6,+8 (taken)

        emit(enc_i(12'd99, 5'd0, 3'b000, 5'd7, OP_OPIMM));
        // 8: addi x7,x0,99 (must be flushed)

        emit(enc_i(12'd1, 5'd0, 3'b000, 5'd8, OP_OPIMM));
        // 9: addi x8,x0,1

        emit(enc_b(13'd8, 5'd6, 5'd3, 3'b001));
        // 10: bne x3,x6,+8 (not taken)

        emit(enc_i(12'd2, 5'd0, 3'b000, 5'd9, OP_OPIMM));
        // 11: addi x9,x0,2

        emit(enc_j(21'd8, 5'd10));
        // 12: jal x10,+8

        emit(enc_i(12'd77, 5'd0, 3'b000, 5'd11, OP_OPIMM));
        // 13: addi x11,x0,77 (must be flushed)

        emit(enc_i(12'd3, 5'd0, 3'b000, 5'd12, OP_OPIMM));
        // 14: addi x12,x0,3

        emit(enc_u(20'h12345, 5'd13, OP_LUI));
        // 15: lui x13,0x12345

        emit(enc_u(20'h00000, 5'd14, OP_AUIPC));
        // 16: auipc x14,0

        emit(enc_i(12'd80, 5'd0, 3'b000, 5'd15, OP_OPIMM));
        // 17: addi x15,x0,80

        emit(enc_i(12'd0, 5'd15, 3'b000, 5'd16, OP_JALR));
        // 18: jalr x16,0(x15)

        emit(enc_i(12'd55, 5'd0, 3'b000, 5'd17, OP_OPIMM));
        // 19: addi x17,x0,55 (must be flushed)

        emit(enc_i(12'hFFF, 5'd0, 3'b000, 5'd18, OP_OPIMM));
        // 20: addi x18,x0,-1

        emit(enc_s(12'd4, 5'd18, 5'd0, 3'b000));
        // 21: sb x18,4(x0)

        emit(enc_i(12'd4, 5'd0, 3'b000, 5'd19, OP_LOAD));
        // 22: lb x19,4(x0)

        emit(enc_i(12'd4, 5'd0, 3'b100, 5'd20, OP_LOAD));
        // 23: lbu x20,4(x0)

        emit(enc_r(7'b0000000, 5'd1, 5'd18, 3'b010, 5'd21));
        // 24: slt x21,x18,x1

        emit(enc_r(7'b0000000, 5'd1, 5'd18, 3'b011, 5'd22));
        // 25: sltu x22,x18,x1

        emit(enc_i(12'd28, 5'd18, 3'b101, 5'd23, OP_OPIMM));
        // 26: srli x23,x18,28

        emit(enc_i(12'h41C, 5'd18, 3'b101, 5'd24, OP_OPIMM));
        // 27: srai x24,x18,28

        emit(enc_j(21'd0, 5'd0));
        // 28: jal x0,0 (infinite loop)

        // ---------------- Run ----------------

        repeat (3) @(negedge clk);
        rst = 0;

        repeat (80) @(posedge clk);
        #1;

        // ---------------- Register checks ----------------

        chk_reg(0,  32'h00000000);
        chk_reg(1,  32'd5);
        chk_reg(2,  32'd10);
        chk_reg(3,  32'd15);
        chk_reg(4,  32'd10);
        chk_reg(5,  32'd10);
        chk_reg(6,  32'd15);

        chk_reg(7,  32'hxxxxxxxx);
        chk_reg(8,  32'd1);
        chk_reg(9,  32'd2);
        chk_reg(10, 32'd52);

        chk_reg(11, 32'hxxxxxxxx);
        chk_reg(12, 32'd3);
        chk_reg(13, 32'h12345000);
        chk_reg(14, 32'd64);
        chk_reg(15, 32'd80);
        chk_reg(16, 32'd76);

        chk_reg(17, 32'hxxxxxxxx);
        chk_reg(18, 32'hFFFFFFFF);
        chk_reg(19, 32'hFFFFFFFF);
        chk_reg(20, 32'h000000FF);
        chk_reg(21, 32'd1);
        chk_reg(22, 32'd0);
        chk_reg(23, 32'h0000000F);
        chk_reg(24, 32'hFFFFFFFF);

        // ---------------- Memory checks ----------------

        chk_mem(0, 32'd10);
        chk_mem(1, 32'h000000FF);

        // ---------------- Final result ----------------

        $display("--------------------------------------");
        $display("Instructions loaded : %0d", n);
        $display("Checks completed     : 26");
        $display("Errors               : %0d", errors);

        if (errors == 0)
            $display("tb_rv32i_core: PASS");
        else
            $display("tb_rv32i_core: FAIL");

        $display("--------------------------------------");

        $finish;
    end

endmodule
