module hazard_unit
    import rv32i_pkg::*;
(
    // ID stage (instruction being decoded)
    input  logic [4:0] id_rs1, id_rs2,
    // EX stage
    input  logic [4:0] ex_rs1, ex_rs2, ex_rd,
    input  logic       ex_mem_read,
    input  logic       ex_redirect,       // taken branch / jal / jalr
    // MEM stage
    input  logic [4:0] mem_rd,
    input  logic       mem_reg_write,
    // WB stage
    input  logic [4:0] wb_rd,
    input  logic       wb_reg_write,

    output fwd_sel_e   fwd_a, fwd_b,
    output logic       pc_en,
    output logic       if_id_en,
    output logic       flush_if_id,
    output logic       flush_id_ex
);

    // Forwarding: EX/MEM has priority over MEM/WB (most recent value wins).
    always_comb begin
        fwd_a = FWD_NONE;
        if      (mem_reg_write && mem_rd != 5'd0 && mem_rd == ex_rs1) fwd_a = FWD_MEM;
        else if (wb_reg_write  && wb_rd  != 5'd0 && wb_rd  == ex_rs1) fwd_a = FWD_WB;

        fwd_b = FWD_NONE;
        if      (mem_reg_write && mem_rd != 5'd0 && mem_rd == ex_rs2) fwd_b = FWD_MEM;
        else if (wb_reg_write  && wb_rd  != 5'd0 && wb_rd  == ex_rs2) fwd_b = FWD_WB;
    end

    // Load-use: load in EX, consumer in ID. One bubble, then MEM/WB forwarding covers it.
    // Conservative: ignores whether the ID instruction really uses rs1/rs2.
    logic load_use;
    assign load_use = ex_mem_read && (ex_rd != 5'd0) &&
                      (ex_rd == id_rs1 || ex_rd == id_rs2);

    // A load in EX and a redirecting instruction in EX are mutually exclusive,
    // so stall and flush never fire together.
    assign pc_en       = ~load_use;
    assign if_id_en    = ~load_use;
    assign flush_if_id = ex_redirect;
    assign flush_id_ex = ex_redirect | load_use;

endmodule