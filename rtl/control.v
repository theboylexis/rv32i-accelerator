// control.v - main decoder + ALU control for the single-cycle core
// Turns the opcode (and funct3/funct7 for the ALU) into datapath control
// signals. Compare with COD Figure 4.22, extended to the full RV32I base.
module control (
    input  wire [31:0] instr,
    output reg         reg_write,
    output reg  [1:0]  alu_src_a,  // 0: rs1, 1: pc, 2: zero
    output reg         alu_src_b,  // 0: rs2, 1: imm
    output reg         mem_read,
    output reg         mem_write,
    output reg  [1:0]  wb_sel,     // 0: alu, 1: memory, 2: pc+4
    output reg         branch,
    output reg         jal,
    output reg         jalr,
    output reg  [3:0]  alu_ctrl,
    output reg         halt,       // ecall/ebreak: stop the core (simulation)
    output reg         illegal
);
    wire [6:0] opcode = instr[6:0];
    wire [2:0] funct3 = instr[14:12];
    wire       f7b5   = instr[30];  // funct7[5]: sub / sra / srai

    localparam OP_R      = 7'b0110011,
               OP_I      = 7'b0010011,
               OP_LOAD   = 7'b0000011,
               OP_STORE  = 7'b0100011,
               OP_BRANCH = 7'b1100011,
               OP_JAL    = 7'b1101111,
               OP_JALR   = 7'b1100111,
               OP_LUI    = 7'b0110111,
               OP_AUIPC  = 7'b0010111,
               OP_FENCE  = 7'b0001111,
               OP_SYSTEM = 7'b1110011;

    always @(*) begin
        // safe defaults: do nothing
        reg_write = 1'b0;  alu_src_a = 2'd0;  alu_src_b = 1'b0;
        mem_read  = 1'b0;  mem_write = 1'b0;  wb_sel    = 2'd0;
        branch    = 1'b0;  jal       = 1'b0;  jalr      = 1'b0;
        alu_ctrl  = 4'b0000;                  // add
        halt      = 1'b0;  illegal   = 1'b0;

        case (opcode)
            OP_R: begin
                reg_write = 1'b1;
                alu_ctrl  = {f7b5, funct3};
            end
            OP_I: begin
                reg_write = 1'b1;
                alu_src_b = 1'b1;
                // only srai uses bit 30; for addi etc. bit 30 is part of the immediate
                alu_ctrl  = (funct3 == 3'b101) ? {f7b5, funct3} : {1'b0, funct3};
            end
            OP_LOAD: begin
                reg_write = 1'b1;  alu_src_b = 1'b1;
                mem_read  = 1'b1;  wb_sel    = 2'd1;
            end
            OP_STORE: begin
                alu_src_b = 1'b1;  mem_write = 1'b1;
            end
            OP_BRANCH: begin
                branch = 1'b1;
            end
            OP_JAL: begin
                reg_write = 1'b1;  jal = 1'b1;  wb_sel = 2'd2;
            end
            OP_JALR: begin
                reg_write = 1'b1;  jalr = 1'b1;  wb_sel = 2'd2;
                alu_src_b = 1'b1;  // target = rs1 + imm
            end
            OP_LUI: begin
                reg_write = 1'b1;  alu_src_a = 2'd2;  alu_src_b = 1'b1;  // 0 + imm
            end
            OP_AUIPC: begin
                reg_write = 1'b1;  alu_src_a = 2'd1;  alu_src_b = 1'b1;  // pc + imm
            end
            OP_FENCE: begin
                // single core, no caches: fence is a no-op
            end
            OP_SYSTEM: begin
                halt = 1'b1;       // ecall / ebreak
            end
            default: begin
                illegal = 1'b1;
            end
        endcase
    end
endmodule
