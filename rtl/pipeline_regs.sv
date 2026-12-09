module if_id_reg
    import rv32i_pkg::*;
(
    input  logic        clk, rst, en, flush,
    input  logic [31:0] pc_in, instr_in,
    output logic [31:0] pc_out, instr_out
);
    always_ff @(posedge clk) begin
        if (rst || flush) begin
            pc_out    <= '0;
            instr_out <= NOP;
        end else if (en) begin
            pc_out    <= pc_in;
            instr_out <= instr_in;
        end
    end
endmodule

module id_ex_reg
    import rv32i_pkg::*;
(
    input  logic        clk, rst, flush,       // flush = squash to bubble (all zeros)
    input  logic [31:0] pc_in, rs1_data_in, rs2_data_in, imm_in,
    input  logic [4:0]  rs1_addr_in, rs2_addr_in, rd_addr_in,
    input  logic [2:0]  funct3_in,
    input  ctrl_t       ctrl_in,
    output logic [31:0] pc_out, rs1_data_out, rs2_data_out, imm_out,
    output logic [4:0]  rs1_addr_out, rs2_addr_out, rd_addr_out,
    output logic [2:0]  funct3_out,
    output ctrl_t       ctrl_out
);
    always_ff @(posedge clk) begin
        if (rst || flush) begin
            pc_out       <= '0;
            rs1_data_out <= '0;
            rs2_data_out <= '0;
            imm_out      <= '0;
            rs1_addr_out <= '0;
            rs2_addr_out <= '0;
            rd_addr_out  <= '0;
            funct3_out   <= '0;
            ctrl_out     <= '0;
        end else begin
            pc_out       <= pc_in;
            rs1_data_out <= rs1_data_in;
            rs2_data_out <= rs2_data_in;
            imm_out      <= imm_in;
            rs1_addr_out <= rs1_addr_in;
            rs2_addr_out <= rs2_addr_in;
            rd_addr_out  <= rd_addr_in;
            funct3_out   <= funct3_in;
            ctrl_out     <= ctrl_in;
        end
    end
endmodule

module ex_mem_reg
    import rv32i_pkg::*;
(
    input  logic        clk, rst,
    input  logic [31:0] alu_result_in, store_data_in,
    input  logic [4:0]  rd_addr_in,
    input  logic [2:0]  funct3_in,
    input  ctrl_t       ctrl_in,
    output logic [31:0] alu_result_out, store_data_out,
    output logic [4:0]  rd_addr_out,
    output logic [2:0]  funct3_out,
    output ctrl_t       ctrl_out
);
    always_ff @(posedge clk) begin
        if (rst) begin
            alu_result_out <= '0;
            store_data_out <= '0;
            rd_addr_out    <= '0;
            funct3_out     <= '0;
            ctrl_out       <= '0;
        end else begin
            alu_result_out <= alu_result_in;
            store_data_out <= store_data_in;
            rd_addr_out    <= rd_addr_in;
            funct3_out     <= funct3_in;
            ctrl_out       <= ctrl_in;
        end
    end
endmodule

module mem_wb_reg (
    input  logic        clk, rst,
    input  logic [31:0] alu_result_in, load_data_in,
    input  logic [4:0]  rd_addr_in,
    input  logic        reg_write_in, mem_to_reg_in,
    output logic [31:0] alu_result_out, load_data_out,
    output logic [4:0]  rd_addr_out,
    output logic        reg_write_out, mem_to_reg_out
);
    always_ff @(posedge clk) begin
        if (rst) begin
            alu_result_out <= '0;
            load_data_out  <= '0;
            rd_addr_out    <= '0;
            reg_write_out  <= 1'b0;
            mem_to_reg_out <= 1'b0;
        end else begin
            alu_result_out <= alu_result_in;
            load_data_out  <= load_data_in;
            rd_addr_out    <= rd_addr_in;
            reg_write_out  <= reg_write_in;
            mem_to_reg_out <= mem_to_reg_in;
        end
    end
endmodule