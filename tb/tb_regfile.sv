module tb_regfile;
    logic        clk = 0, rst, wr_en;
    logic [4:0]  rd_addr, rs1_addr, rs2_addr;
    logic [31:0] wr_data, rs1_data, rs2_data;
    int          errors = 0;

    regfile dut (.*);
    always #5 clk = ~clk;

    task automatic chk(string name, logic [31:0] got, exp);
        if (got !== exp) begin
            $error("%s got=%h exp=%h", name, got, exp);
            errors++;
        end
    endtask

    initial begin
        rst = 1; wr_en = 0; rd_addr = 0; wr_data = 0; rs1_addr = 0; rs2_addr = 0;
        repeat (2) @(negedge clk);
        rst = 0;
        #1 chk("x0 after reset", rs1_data, 32'd0);

        // write x5, x6 on consecutive edges
        @(negedge clk); wr_en = 1; rd_addr = 5; wr_data = 32'hDEADBEEF;
        @(negedge clk); rd_addr = 6; wr_data = 32'hCAFEF00D;
        @(negedge clk); wr_en = 0;

        // two simultaneous reads
        rs1_addr = 5; rs2_addr = 6; #1;
        chk("rs1=x5", rs1_data, 32'hDEADBEEF);
        chk("rs2=x6", rs2_data, 32'hCAFEF00D);

        // async read: change address mid-cycle, no clock edge
        rs1_addr = 6; #1;
        chk("async rs1 retarget", rs1_data, 32'hCAFEF00D);

        // x0 write attempt, with and without bypass path
        @(negedge clk); wr_en = 1; rd_addr = 0; wr_data = 32'hFFFFFFFF; rs1_addr = 0; #1;
        chk("x0 no bypass", rs1_data, 32'd0);
        @(negedge clk); wr_en = 0; #1;
        chk("x0 after write attempt", rs1_data, 32'd0);

        // write-through bypass: same-cycle read of the register being written
        @(negedge clk); wr_en = 1; rd_addr = 9; wr_data = 32'h12345678; rs2_addr = 9; #1;
        chk("bypass rs2", rs2_data, 32'h12345678);
        @(negedge clk); wr_en = 0; #1;
        chk("x9 retained after edge", rs2_data, 32'h12345678);

        if (errors == 0) $display("tb_regfile: PASS");
        else             $display("tb_regfile: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule