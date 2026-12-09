// Data memory: sync write (byte/half/word), async read with LB/LH/LBU/LHU/LW extraction.
// funct3 uses the same encoding for loads and stores. Misaligned accesses are not handled.
module dmem #(
    parameter int DEPTH_WORDS = 1024
) (
    input  logic        clk,
    input  logic        mem_write,
    input  logic [2:0]  funct3,
    input  logic [31:0] addr,
    input  logic [31:0] wdata,
    output logic [31:0] rdata
);
    localparam int AW = $clog2(DEPTH_WORDS);

    logic [31:0] mem [DEPTH_WORDS] = '{default: '0};

    wire [AW-1:0] widx = addr[AW+1:2];
    wire [1:0]    boff = addr[1:0];

    // ---- store: read-modify-write of one word ----
    logic [31:0] wr_word;
    always_comb begin
        wr_word = mem[widx];
        case (funct3[1:0])
            2'b00:   wr_word[8*boff +: 8]            = wdata[7:0];    // SB
            2'b01:   wr_word[(boff[1] ? 16 : 0) +: 16] = wdata[15:0]; // SH
            default: wr_word                         = wdata;         // SW
        endcase
    end

    always_ff @(posedge clk) begin
        if (mem_write) mem[widx] <= wr_word;
    end

    // ---- load ----
    logic [31:0] raw;
    logic [7:0]  b;
    logic [15:0] h;
    always_comb begin
        raw = mem[widx];
        b   = raw[8*boff +: 8];
        h   = boff[1] ? raw[31:16] : raw[15:0];
        case (funct3)
            3'b000:  rdata = {{24{b[7]}},  b};   // LB
            3'b001:  rdata = {{16{h[15]}}, h};   // LH
            3'b100:  rdata = {24'b0, b};         // LBU
            3'b101:  rdata = {16'b0, h};         // LHU
            default: rdata = raw;                // LW
        endcase
    end
endmodule