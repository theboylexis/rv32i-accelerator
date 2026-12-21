// rv32i_single_cycle.v - single-cycle RV32I core (milestone M0.5)
// Every instruction completes in one clock cycle:
//   fetch -> decode/read registers -> execute -> memory -> write back
// The pipelined core (M1) will split this same datapath into 5 stages.
module rv32i_single_cycle #(
    parameter RESET_PC  = 32'h0040_0000,
    parameter IMEM_FILE  = "",
    parameter IMEM_DEPTH = 4096,     // words
    parameter DMEM_DEPTH = 1024      // words
) (
    input  wire        clk,
    input  wire        rst,
    output wire [31:0] pc_out,
    output wire        halted,
    input  wire [4:0]  dbg_rs,      // debug: register to read out (FPGA LEDs)
    output wire [31:0] dbg_rd      // high once ecall/ebreak or a jump-to-self is reached
);
    // ---------------- fetch ----------------
    wire [31:0] pc, pc_next, instr;
    wire [31:0] pc_plus4 = pc + 32'd4;

    pc_reg #(.RESET_PC(RESET_PC)) u_pc (
        .clk(clk), .rst(rst), .pc_next(pc_next), .pc(pc)
    );

    imem #(.BASE(RESET_PC), .DEPTH(IMEM_DEPTH), .INIT_FILE(IMEM_FILE)) u_imem (
        .addr(pc), .instr(instr)
    );

    // ---------------- decode ----------------
    wire [4:0] rs1 = instr[19:15];
    wire [4:0] rs2 = instr[24:20];
    wire [4:0] rd  = instr[11:7];
    wire [2:0] funct3 = instr[14:12];

    wire       reg_write, alu_src_b, mem_read, mem_write, branch, jal, jalr, halt, illegal;
    wire [1:0] alu_src_a, wb_sel;
    wire [3:0] alu_ctrl;

    control u_ctrl (
        .instr(instr), .reg_write(reg_write), .alu_src_a(alu_src_a), .alu_src_b(alu_src_b),
        .mem_read(mem_read), .mem_write(mem_write), .wb_sel(wb_sel), .branch(branch),
        .jal(jal), .jalr(jalr), .alu_ctrl(alu_ctrl), .halt(halt), .illegal(illegal)
    );

    wire [31:0] rs1_data, rs2_data, wb_data, imm;

    regfile u_rf (
        .clk(clk), .we(reg_write & ~halted), .rs1(rs1), .rs2(rs2), .rd(rd),
        .wd(wb_data), .rd1(rs1_data), .rd2(rs2_data),
        .dbg_rs(dbg_rs), .dbg_rd(dbg_rd)
    );

    immgen u_imm (.instr(instr), .imm(imm));

    // ---------------- execute ----------------
    wire [31:0] alu_a = (alu_src_a == 2'd1) ? pc :
                        (alu_src_a == 2'd2) ? 32'd0 : rs1_data;
    wire [31:0] alu_b = alu_src_b ? imm : rs2_data;
    wire [31:0] alu_y;

    alu u_alu (.a(alu_a), .b(alu_b), .alu_ctrl(alu_ctrl), .y(alu_y));

    wire take;
    branch_unit u_br (
        .branch(branch), .funct3(funct3), .a(rs1_data), .b(rs2_data), .take(take)
    );

    // ---------------- memory ----------------
    wire [31:0] mem_rdata;
    dmem #(.DEPTH(DMEM_DEPTH)) u_dmem (
        .clk(clk), .mem_read(mem_read), .mem_write(mem_write & ~halted), .funct3(funct3),
        .addr(alu_y), .wdata(rs2_data), .rdata(mem_rdata)
    );

    // ---------------- write back ----------------
    assign wb_data = (wb_sel == 2'd1) ? mem_rdata :
                     (wb_sel == 2'd2) ? pc_plus4  : alu_y;

    // ---------------- next PC ----------------
    wire [31:0] pc_target = pc + imm;                       // branches and jal
    wire [31:0] pc_seq    = jalr          ? {alu_y[31:1], 1'b0} :
                            (jal | take)  ? pc_target : pc_plus4;

    // Stop on ecall/ebreak. A jump to itself (end: jal x0, end) also counts as
    // "finished" for the testbench, but the core keeps looping as RARS does.
    reg halted_r;
    always @(posedge clk) begin
        if (rst)       halted_r <= 1'b0;
        else if (halt) halted_r <= 1'b1;
    end

    assign pc_next = (halt | halted_r) ? pc : pc_seq;
    assign halted  = halted_r | halt | (pc_seq == pc);
    assign pc_out  = pc;
endmodule
