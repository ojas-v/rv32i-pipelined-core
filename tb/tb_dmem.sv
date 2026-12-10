
`timescale 1ns / 1ps

module tb_dmem;

    logic clk;
    logic mem_write;
    logic [2:0] funct3;
    logic [31:0] addr;
    logic [31:0] wdata;
    logic [31:0] rdata;

    integer errors;
    integer checks;

    // DUT
    dmem #(
        .DEPTH_WORDS(1024)
    ) dut (
        .clk       (clk),
        .mem_write (mem_write),
        .funct3    (funct3),
        .addr      (addr),
        .wdata     (wdata),
        .rdata     (rdata)
    );

    // 10 ns clock
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // Perform a synchronous memory write.
    task automatic write_mem(
        input logic [31:0] write_addr,
        input logic [2:0]  write_funct3,
        input logic [31:0] write_data
    );
        begin
            @(negedge clk);
            addr      = write_addr;
            funct3    = write_funct3;
            wdata     = write_data;
            mem_write = 1'b1;

            @(posedge clk);
            #1;
            mem_write = 1'b0;
        end
    endtask

    // Check an asynchronous memory read.
    task automatic check_read(
        input logic [31:0] read_addr,
        input logic [2:0]  read_funct3,
        input logic [31:0] expected,
        input string       test_name
    );
        begin
            @(negedge clk);
            addr   = read_addr;
            funct3 = read_funct3;

            #1;
            checks = checks + 1;

            if (rdata !== expected) begin
                $display(
                    "FAIL: %s | Expected: %h | Got: %h",
                    test_name, expected, rdata
                );
                errors = errors + 1;
            end
            else begin
                $display(
                    "PASS: %s | Result: %h",
                    test_name, rdata
                );
            end
        end
    endtask

    initial begin
        mem_write = 1'b0;
        funct3    = 3'b010;
        addr      = 32'b0;
        wdata     = 32'b0;
        errors    = 0;
        checks    = 0;

        // Allow initial memory initialization.
        #2;

        // ------------------------------------------------
        // 1. SW and load tests
        // ------------------------------------------------

        write_mem(32'd0, 3'b010, 32'h80FF7F01);

        check_read(32'd0, 3'b010, 32'h80FF7F01, "LW");

        // Signed byte loads
        check_read(32'd0, 3'b000, 32'h00000001, "LB offset 0");
        check_read(32'd1, 3'b000, 32'h0000007F, "LB offset 1");
        check_read(32'd2, 3'b000, 32'hFFFFFFFF, "LB offset 2");
        check_read(32'd3, 3'b000, 32'hFFFFFF80, "LB offset 3");

        // Unsigned byte loads
        check_read(32'd0, 3'b100, 32'h00000001, "LBU offset 0");
        check_read(32'd1, 3'b100, 32'h0000007F, "LBU offset 1");
        check_read(32'd2, 3'b100, 32'h000000FF, "LBU offset 2");
        check_read(32'd3, 3'b100, 32'h00000080, "LBU offset 3");

        // Signed halfword loads
        check_read(32'd0, 3'b001, 32'h00007F01, "LH offset 0");
        check_read(32'd2, 3'b001, 32'hFFFF80FF, "LH offset 2");

        // Unsigned halfword loads
        check_read(32'd0, 3'b101, 32'h00007F01, "LHU offset 0");
        check_read(32'd2, 3'b101, 32'h000080FF, "LHU offset 2");

        // ------------------------------------------------
        // 2. SB tests and byte preservation
        // ------------------------------------------------

        write_mem(32'd4, 3'b010, 32'hAABBCCDD);

        write_mem(32'd4, 3'b000, 32'h00000011);
        check_read(32'd4, 3'b010, 32'hAABBCC11, "SB offset 0");

        write_mem(32'd5, 3'b000, 32'h00000022);
        check_read(32'd4, 3'b010, 32'hAABB2211, "SB offset 1");

        write_mem(32'd6, 3'b000, 32'h00000033);
        check_read(32'd4, 3'b010, 32'hAA332211, "SB offset 2");

        write_mem(32'd7, 3'b000, 32'h00000044);
        check_read(32'd4, 3'b010, 32'h44332211, "SB offset 3");

        // ------------------------------------------------
        // 3. SH tests and halfword preservation
        // ------------------------------------------------

        write_mem(32'd8, 3'b010, 32'h11223344);

        write_mem(32'd8, 3'b001, 32'h0000A1B2);
        check_read(32'd8, 3'b010, 32'h1122A1B2, "SH offset 0");

        write_mem(32'd10, 3'b001, 32'h0000C3D4);
        check_read(32'd8, 3'b010, 32'hC3D4A1B2, "SH offset 2");

        // ------------------------------------------------
        // 4. Unsupported store encoding
        // ------------------------------------------------

        write_mem(32'd8, 3'b011, 32'hDEADBEEF);
        check_read(32'd8, 3'b010, 32'hC3D4A1B2,
                   "Unsupported store must not modify memory");

        // ------------------------------------------------
        // Final result
        // ------------------------------------------------

        $display("-----------------------------------");
        $display("Checks completed : %0d", checks);
        $display("Errors           : %0d", errors);

        if (errors == 0)
            $display("PASS: all data-memory tests passed");
        else
            $display("FAIL: data-memory tests failed");

        $display("-----------------------------------");

        $finish;
    end

endmodule
