package rv32i_pkg;

    typedef enum logic [3:0] {
        ALU_ADD   = 4'd0,
        ALU_SUB   = 4'd1,
        ALU_SLL   = 4'd2,
        ALU_SLT   = 4'd3,
        ALU_SLTU  = 4'd4,
        ALU_XOR   = 4'd5,
        ALU_SRL   = 4'd6,
        ALU_SRA   = 4'd7,
        ALU_OR    = 4'd8,
        ALU_AND   = 4'd9,
        ALU_PASSB = 4'd10   // LUI
    } alu_op_e;

    typedef enum logic [1:0] {
        FWD_NONE = 2'd0,    // use register-file value read in ID
        FWD_WB   = 2'd1,    // from MEM/WB (final write-back value)
        FWD_MEM  = 2'd2     // from EX/MEM (ALU result)
    } fwd_sel_e;

    // Control word generated in ID, carried down the pipe
    typedef struct packed {
        logic    reg_write;
        logic    mem_read;       // load; also selects load data at WB
        logic    mem_write;
        logic    alu_src_a_pc;   // 1: A = pc, 0: A = rs1
        logic    alu_src_b_imm;  // 1: B = imm, 0: B = rs2
        logic    branch;
        logic    jal;
        logic    jalr;
        alu_op_e alu_op;
    } ctrl_t;

    localparam logic [31:0] NOP = 32'h0000_0013;   // addi x0, x0, 0

    localparam logic [6:0] OP_LOAD   = 7'b0000011;
    localparam logic [6:0] OP_OPIMM  = 7'b0010011;
    localparam logic [6:0] OP_AUIPC  = 7'b0010111;
    localparam logic [6:0] OP_STORE  = 7'b0100011;
    localparam logic [6:0] OP_OP     = 7'b0110011;
    localparam logic [6:0] OP_LUI    = 7'b0110111;
    localparam logic [6:0] OP_BRANCH = 7'b1100011;
    localparam logic [6:0] OP_JALR   = 7'b1100111;
    localparam logic [6:0] OP_JAL    = 7'b1101111;

endpackage