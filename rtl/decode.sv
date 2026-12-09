module decode
    import rv32i_pkg::*;
(
    input  logic        clk,
    input  logic        rst,
    input  logic [31:0] instr,

    // write-back port into the register file
    input  logic        wb_we,
    input  logic [4:0]  wb_rd,
    input  logic [31:0] wb_data,

    output logic [31:0] rs1_data,
    output logic [31:0] rs2_data,
    output logic [31:0] imm,
    output logic [4:0]  rs1_addr,
    output logic [4:0]  rs2_addr,
    output logic [4:0]  rd_addr,      // instruction's destination field
    output logic [2:0]  funct3,
    output ctrl_t       ctrl
);

    assign rs1_addr = instr[19:15];
    assign rs2_addr = instr[24:20];
    assign rd_addr  = instr[11:7];
    assign funct3   = instr[14:12];

    regfile u_regfile (
        .clk      (clk),
        .rst      (rst),
        .wr_en    (wb_we),
        .rd_addr  (wb_rd),
        .wr_data  (wb_data),
        .rs1_addr (rs1_addr),
        .rs2_addr (rs2_addr),
        .rs1_data (rs1_data),
        .rs2_data (rs2_data)
    );

    imm_decode u_imm (.instr(instr), .imm(imm));

    control_unit u_ctrl (
        .opcode   (instr[6:0]),
        .funct3   (funct3),
        .funct7_5 (instr[30]),
        .ctrl     (ctrl)
    );

endmodule