
module decode
    import rv32i_pkg::*;
(
    input  logic        clk,
    input  logic        rst,
    input  logic [31:0] instr,

    // Write-back port into the register file.
    input  logic        wb_we,
    input  logic [4:0]  wb_rd,
    input  logic [31:0] wb_data,

    output logic [31:0] rs1_data,
    output logic [31:0] rs2_data,
    output logic [31:0] imm,
    output logic [4:0]  rs1_addr,
    output logic [4:0]  rs2_addr,
    output logic [4:0]  rd_addr,
    output logic [2:0]  funct3,
    output ctrl_t       ctrl
);

    // Internal register-file read outputs.
    logic [31:0] rf_rs1_data;
    logic [31:0] rf_rs2_data;

    // Extract instruction fields.
    assign rs1_addr = instr[19:15];
    assign rs2_addr = instr[24:20];
    assign rd_addr  = instr[11:7];
    assign funct3   = instr[14:12];

    // Register file.
    regfile u_regfile (
        .clk      (clk),
        .rst      (rst),
        .wr_en    (wb_we),
        .rd_addr  (wb_rd),
        .wr_data  (wb_data),
        .rs1_addr (rs1_addr),
        .rs2_addr (rs2_addr),
        .rs1_data (rf_rs1_data),
        .rs2_data (rf_rs2_data)
    );

    // WB-to-ID bypass.
    // Prefer the newest write-back value over the register-file value.
    always_comb begin

        rs1_data = rf_rs1_data;
        rs2_data = rf_rs2_data;

        if (wb_we && (wb_rd != 5'd0) &&
            (wb_rd == rs1_addr))
            rs1_data = wb_data;

        if (wb_we && (wb_rd != 5'd0) &&
            (wb_rd == rs2_addr))
            rs2_data = wb_data;

    end

    // Immediate generator.
    imm_decode u_imm (
        .instr (instr),
        .imm   (imm)
    );

    // Control unit.
    control_unit u_ctrl (
        .opcode (instr[6:0]),
        .funct3 (funct3),
        .funct7 (instr[31:25]),
        .ctrl   (ctrl)
    );

endmodule
