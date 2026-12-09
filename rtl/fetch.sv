module fetch (
    input  logic        clk,
    input  logic        rst,
    input  logic        pc_en,         // low = hold PC (load-use stall)
    input  logic        redirect,      // taken branch / jump resolved in EX
    input  logic [31:0] redirect_pc,
    output logic [31:0] pc
);
    always_ff @(posedge clk) begin
        if (rst)           pc <= '0;
        else if (redirect) pc <= redirect_pc;
        else if (pc_en)    pc <= pc + 32'd4;
    end
endmodule