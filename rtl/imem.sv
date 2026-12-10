
// Instruction Memory
// Asynchronous-read, word-addressed ROM.
// Harvard architecture: instruction memory has no write port.

module imem #(
    parameter int DEPTH_WORDS = 1024,
    parameter string INIT_FILE = ""
) (
    input  logic [31:0] addr,
    output logic [31:0] instr
);

    // Number of address bits required to index the memory.
    localparam int AW = $clog2(DEPTH_WORDS);

    // 32-bit instruction memory.
    logic [31:0] mem [0:DEPTH_WORDS-1];

    // Initialize memory with RISC-V NOP instructions.
    // Optionally overwrite contents using an external .hex file.
    integer i;

    initial begin
        for (i = 0; i < DEPTH_WORDS; i = i + 1) begin
            mem[i] = 32'h00000013;
        end

        if (INIT_FILE != "") begin
            $readmemh(INIT_FILE, mem);
        end
    end

    // Word-aligned instruction fetch.
    // PC[1:0] are ignored because RV32I instructions are 32 bits.
    always_comb begin
        if (addr[1:0] == 2'b00)
            instr = mem[addr[AW+1:2]];
        else
            instr = 32'h00000013;
    end

endmodule
