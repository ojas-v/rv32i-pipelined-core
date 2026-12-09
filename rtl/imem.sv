// Instruction memory: async-read ROM, word-addressed internally. Harvard: no write port.
module imem #(
    parameter int    DEPTH_WORDS = 1024,
    parameter string INIT_FILE   = ""
) (
    input  logic [31:0] addr,
    output logic [31:0] instr
);
    localparam int AW = $clog2(DEPTH_WORDS);

    logic [31:0] mem [DEPTH_WORDS] = '{default: 32'h0000_0013};  // NOP-filled

    initial if (INIT_FILE != "") $readmemh(INIT_FILE, mem);

    assign instr = mem[addr[AW+1:2]];
endmodule