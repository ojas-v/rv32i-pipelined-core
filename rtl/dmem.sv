
// Data Memory
// Supports SB, SH, SW stores and LB, LH, LW, LBU, LHU loads.
// Synchronous writes, asynchronous reads.
// Misaligned halfword and word accesses are not supported.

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

    // 32-bit data memory.
    logic [31:0] mem [0:DEPTH_WORDS-1] = '{default: 32'b0};

    // Word index and byte offset.
    wire [AW-1:0] widx = addr[AW+1:2];
    wire [1:0]    boff = addr[1:0];

    // --------------------------------------------------
    // STORE: synchronous byte-enable writes
    // --------------------------------------------------

    always_ff @(posedge clk) begin
        if (mem_write) begin

            case (funct3)

                3'b000: begin // SB: Store Byte
                    mem[widx][8*boff +: 8] <= wdata[7:0];
                end

                3'b001: begin // SH: Store Halfword
                    if (boff[1] == 1'b0)
                        mem[widx][15:0] <= wdata[15:0];
                    else
                        mem[widx][31:16] <= wdata[15:0];
                end

                3'b010: begin // SW: Store Word
                    mem[widx] <= wdata;
                end

                default: begin
                    // Unsupported store encoding: no write.
                end

            endcase
        end
    end

    // --------------------------------------------------
    // LOAD: asynchronous read and data extraction
    // --------------------------------------------------

    logic [31:0] raw;
    logic [7:0]  b;
    logic [15:0] h;

    always_comb begin

        raw = mem[widx];

        b = raw[8*boff +: 8];

        if (boff[1] == 1'b0)
            h = raw[15:0];
        else
            h = raw[31:16];

        rdata = 32'b0;

        case (funct3)

            3'b000: begin // LB: Load Byte (signed)
                rdata = {{24{b[7]}}, b};
            end

            3'b001: begin // LH: Load Halfword (signed)
                rdata = {{16{h[15]}}, h};
            end

            3'b010: begin // LW: Load Word
                rdata = raw;
            end

            3'b100: begin // LBU: Load Byte Unsigned
                rdata = {24'b0, b};
            end

            3'b101: begin // LHU: Load Halfword Unsigned
                rdata = {16'b0, h};
            end

            default: begin
                rdata = 32'b0;
            end

        endcase
    end

endmodule
