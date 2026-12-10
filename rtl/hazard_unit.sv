
module hazard_unit
    import rv32i_pkg::*;
(
    // ID stage.
    input  logic [6:0] id_opcode,
    input  logic [4:0] id_rs1,
    input  logic [4:0] id_rs2,

    // EX stage.
    input  logic [4:0] ex_rs1,
    input  logic [4:0] ex_rs2,
    input  logic [4:0] ex_rd,
    input  logic       ex_mem_read,
    input  logic       ex_redirect,

    // MEM stage.
    input  logic [4:0] mem_rd,
    input  logic       mem_reg_write,

    // WB stage.
    input  logic [4:0] wb_rd,
    input  logic       wb_reg_write,

    output fwd_sel_e   fwd_a,
    output fwd_sel_e   fwd_b,
    output logic       pc_en,
    output logic       if_id_en,
    output logic       flush_if_id,
    output logic       flush_id_ex
);

    logic uses_rs1;
    logic uses_rs2;
    logic load_use;

    // Determine which source registers the ID instruction uses.
    always_comb begin

        uses_rs1 = 1'b0;
        uses_rs2 = 1'b0;

        case (id_opcode)

            // R-type: ADD, SUB, shifts, comparisons, logical ops.
            OP_OP: begin
                uses_rs1 = 1'b1;
                uses_rs2 = 1'b1;
            end

            // I-type arithmetic.
            OP_OPIMM: begin
                uses_rs1 = 1'b1;
            end

            // Loads.
            OP_LOAD: begin
                uses_rs1 = 1'b1;
            end

            // Stores.
            OP_STORE: begin
                uses_rs1 = 1'b1;
                uses_rs2 = 1'b1;
            end

            // Conditional branches.
            OP_BRANCH: begin
                uses_rs1 = 1'b1;
                uses_rs2 = 1'b1;
            end

            // JALR.
            OP_JALR: begin
                uses_rs1 = 1'b1;
            end

            // JAL, LUI, AUIPC and unsupported opcodes
            // do not use register source operands.
            default: begin
                uses_rs1 = 1'b0;
                uses_rs2 = 1'b0;
            end

        endcase
    end

    // Forwarding logic.
    // EX/MEM has priority over MEM/WB.
    always_comb begin

        fwd_a = FWD_NONE;

        if (mem_reg_write &&
            (mem_rd != 5'd0) &&
            (mem_rd == ex_rs1))
            fwd_a = FWD_MEM;

        else if (wb_reg_write &&
                 (wb_rd != 5'd0) &&
                 (wb_rd == ex_rs1))
            fwd_a = FWD_WB;


        fwd_b = FWD_NONE;

        if (mem_reg_write &&
            (mem_rd != 5'd0) &&
            (mem_rd == ex_rs2))
            fwd_b = FWD_MEM;

        else if (wb_reg_write &&
                 (wb_rd != 5'd0) &&
                 (wb_rd == ex_rs2))
            fwd_b = FWD_WB;

    end

    // Load-use hazard detection.
    assign load_use =
        ex_mem_read &&
        (ex_rd != 5'd0) &&
        (
            (uses_rs1 && (ex_rd == id_rs1)) ||
            (uses_rs2 && (ex_rd == id_rs2))
        );

    // Pipeline control.
    assign pc_en       = ~load_use;
    assign if_id_en    = ~load_use;

    assign flush_if_id = ex_redirect;
    assign flush_id_ex = ex_redirect | load_use;

endmodule
