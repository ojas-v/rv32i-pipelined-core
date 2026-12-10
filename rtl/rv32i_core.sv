module rv32i_core
    import rv32i_pkg::*;
(
    input logic clk,
    input logic rst,

    // Debug outputs
    output logic [31:0] debug_pc,
    output logic        debug_wb_we,
    output logic [4:0]  debug_wb_rd,
    output logic [31:0] debug_wb_data
);

    // ---------------- signal declarations ----------------
    // IF
    logic [31:0] if_pc, if_instr;
    // ID
    logic [31:0] id_pc, id_instr, id_rs1_data, id_rs2_data, id_imm;
    logic [4:0]  id_rs1_addr, id_rs2_addr, id_rd_addr;
    logic [2:0]  id_funct3;
    ctrl_t       id_ctrl;
    // EX
    logic [31:0] ex_pc, ex_rs1_data, ex_rs2_data, ex_imm;
    logic [4:0]  ex_rs1_addr, ex_rs2_addr, ex_rd_addr;
    logic [2:0]  ex_funct3;
    ctrl_t       ex_ctrl;
    logic [31:0] ex_rs1_fwd, ex_rs2_fwd, alu_a, alu_b, alu_result, ex_result;
    logic [31:0] branch_target, ex_redirect_pc;
    logic        br_taken, ex_redirect;
    // MEM
    logic [31:0] mem_alu_result, mem_store_data, mem_load_data;
    logic [4:0]  mem_rd_addr;
    logic [2:0]  mem_funct3;
    ctrl_t       mem_ctrl;
    // WB
    logic [31:0] wb_alu_result, wb_load_data, wb_data;
    logic [4:0]  wb_rd;
    logic        wb_reg_write, wb_mem_to_reg;
    // hazard control
    fwd_sel_e    fwd_a, fwd_b;
    logic        pc_en, if_id_en, flush_if_id, flush_id_ex;

    // ---------------- IF ----------------
    fetch u_fetch (
        .clk(clk), .rst(rst), .pc_en(pc_en),
        .redirect(ex_redirect), .redirect_pc(ex_redirect_pc),
        .pc(if_pc)
    );

    imem u_imem (.addr(if_pc), .instr(if_instr));

    if_id_reg u_if_id (
        .clk(clk), .rst(rst), .en(if_id_en), .flush(flush_if_id),
        .pc_in(if_pc), .instr_in(if_instr),
        .pc_out(id_pc), .instr_out(id_instr)
    );

    // ---------------- ID ----------------
    decode u_decode (
        .clk(clk), .rst(rst), .instr(id_instr),
        .wb_we(wb_reg_write), .wb_rd(wb_rd), .wb_data(wb_data),
        .rs1_data(id_rs1_data), .rs2_data(id_rs2_data), .imm(id_imm),
        .rs1_addr(id_rs1_addr), .rs2_addr(id_rs2_addr), .rd_addr(id_rd_addr),
        .funct3(id_funct3), .ctrl(id_ctrl)
    );

    id_ex_reg u_id_ex (
        .clk(clk), .rst(rst), .flush(flush_id_ex),
        .pc_in(id_pc), .rs1_data_in(id_rs1_data), .rs2_data_in(id_rs2_data), .imm_in(id_imm),
        .rs1_addr_in(id_rs1_addr), .rs2_addr_in(id_rs2_addr), .rd_addr_in(id_rd_addr),
        .funct3_in(id_funct3), .ctrl_in(id_ctrl),
        .pc_out(ex_pc), .rs1_data_out(ex_rs1_data), .rs2_data_out(ex_rs2_data), .imm_out(ex_imm),
        .rs1_addr_out(ex_rs1_addr), .rs2_addr_out(ex_rs2_addr), .rd_addr_out(ex_rd_addr),
        .funct3_out(ex_funct3), .ctrl_out(ex_ctrl)
    );

    // ---------------- EX ----------------
    always_comb begin
        case (fwd_a)
            FWD_MEM: ex_rs1_fwd = mem_alu_result;
            FWD_WB:  ex_rs1_fwd = wb_data;
            default: ex_rs1_fwd = ex_rs1_data;
        endcase
        case (fwd_b)
            FWD_MEM: ex_rs2_fwd = mem_alu_result;
            FWD_WB:  ex_rs2_fwd = wb_data;
            default: ex_rs2_fwd = ex_rs2_data;
        endcase
    end

    assign alu_a = ex_ctrl.alu_src_a_pc  ? ex_pc  : ex_rs1_fwd;
    assign alu_b = ex_ctrl.alu_src_b_imm ? ex_imm : ex_rs2_fwd;

    alu u_alu (
        .alu_op(ex_ctrl.alu_op), .a(alu_a), .b(alu_b),
        .result(alu_result), .zero()
    );

    branch_unit u_br (
        .funct3(ex_funct3), .a(ex_rs1_fwd), .b(ex_rs2_fwd), .taken(br_taken)
    );

    assign branch_target  = ex_pc + ex_imm;                       // BRANCH and JAL
    assign ex_redirect_pc = ex_ctrl.jalr ? {alu_result[31:1], 1'b0} : branch_target;
    assign ex_redirect    = (ex_ctrl.branch & br_taken) | ex_ctrl.jal | ex_ctrl.jalr;

    // Link value for JAL/JALR replaces the ALU result on the way to rd
    assign ex_result = (ex_ctrl.jal | ex_ctrl.jalr) ? (ex_pc + 32'd4) : alu_result;

    ex_mem_reg u_ex_mem (
        .clk(clk), .rst(rst),
        .alu_result_in(ex_result), .store_data_in(ex_rs2_fwd),
        .rd_addr_in(ex_rd_addr), .funct3_in(ex_funct3), .ctrl_in(ex_ctrl),
        .alu_result_out(mem_alu_result), .store_data_out(mem_store_data),
        .rd_addr_out(mem_rd_addr), .funct3_out(mem_funct3), .ctrl_out(mem_ctrl)
    );

    // ---------------- MEM ----------------
    dmem u_dmem (
        .clk(clk), .mem_write(mem_ctrl.mem_write), .funct3(mem_funct3),
        .addr(mem_alu_result), .wdata(mem_store_data), .rdata(mem_load_data)
    );

    mem_wb_reg u_mem_wb (
        .clk(clk), .rst(rst),
        .alu_result_in(mem_alu_result), .load_data_in(mem_load_data),
        .rd_addr_in(mem_rd_addr),
        .reg_write_in(mem_ctrl.reg_write), .mem_to_reg_in(mem_ctrl.mem_read),
        .alu_result_out(wb_alu_result), .load_data_out(wb_load_data),
        .rd_addr_out(wb_rd),
        .reg_write_out(wb_reg_write), .mem_to_reg_out(wb_mem_to_reg)
    );

    // ---------------- WB ----------------
    assign wb_data = wb_mem_to_reg ? wb_load_data : wb_alu_result;

    // ---------------- debug outputs ----------------
assign debug_pc      = if_pc;
assign debug_wb_we   = wb_reg_write;
assign debug_wb_rd   = wb_rd;
assign debug_wb_data = wb_data;

    // ---------------- hazards ----------------
    hazard_unit u_hazard (
        .id_opcode(id_instr[6:0]),
        .id_rs1(id_rs1_addr),
        .id_rs2(id_rs2_addr),
        .ex_rs1(ex_rs1_addr), .ex_rs2(ex_rs2_addr), .ex_rd(ex_rd_addr),
        .ex_mem_read(ex_ctrl.mem_read), .ex_redirect(ex_redirect),
        .mem_rd(mem_rd_addr), .mem_reg_write(mem_ctrl.reg_write),
        .wb_rd(wb_rd), .wb_reg_write(wb_reg_write),
        .fwd_a(fwd_a), .fwd_b(fwd_b),
        .pc_en(pc_en), .if_id_en(if_id_en),
        .flush_if_id(flush_if_id), .flush_id_ex(flush_id_ex)
    );

endmodule