module regfile (
    input  logic        clk,
    input  logic        rst,        // active-high, sync, initializes x0 only

    input  logic        wr_en,
    input  logic [4:0]  rd_addr,    // write destination
    input  logic [31:0] wr_data,

    input  logic [4:0]  rs1_addr,
    input  logic [4:0]  rs2_addr,
    output logic [31:0] rs1_data,
    output logic [31:0] rs2_data
);

    logic [31:0] rf [32];

    // Sync write. x0 is written only by reset, never by software.
    always_ff @(posedge clk) begin
        if (rst)
            rf[0] <= '0;
        else if (wr_en && (rd_addr != 5'd0))
            rf[rd_addr] <= wr_data;
    end

    // Async read with write-through bypass (WB -> ID same-cycle hazard).
    // rd_addr != 0 guard keeps x0 from ever being forwarded a nonzero value.
    wire byp1 = wr_en && (rd_addr != 5'd0) && (rd_addr == rs1_addr);
    wire byp2 = wr_en && (rd_addr != 5'd0) && (rd_addr == rs2_addr);

    always_comb begin
        rs1_data = byp1 ? wr_data : rf[rs1_addr];
        rs2_data = byp2 ? wr_data : rf[rs2_addr];
    end

endmodule