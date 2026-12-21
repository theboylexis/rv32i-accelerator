// rv32i_pipelined.v - 5-stage pipelined RV32I core (milestone M1)
//
//   IF  -> fetch instruction at PC
//   ID  -> decode, read registers, build immediate
//   EX  -> ALU, branch decision, jump target
//   MEM -> data memory access
//   WB  -> write result to the register file
//
// Hazard handling (COD 4.8-4.9):
//   * Forwarding  : EX operands come from EX/MEM or MEM/WB when a newer
//                   result is not yet in the register file.
//   * WB->ID bypass: a value being written this cycle is read in ID directly.
//   * Load-use    : a load followed by a dependent instruction stalls one cycle.
//   * Control     : branches and jumps resolve in EX (predict not taken);
//                   a taken branch/jump flushes the two younger instructions.
//   * ecall       : stops fetching; older instructions drain, then the core halts.
//
// Reuses the single-cycle core's modules (control, alu, immgen, regfile, ...).
module rv32i_pipelined #(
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
    output wire [31:0] dbg_rd
);
    localparam NOP = 32'h0000_0013;   // addi x0, x0, 0

    // ------------------------------------------------------------------
    // hazard / control signals (computed further down)
    // ------------------------------------------------------------------
    wire stall;        // load-use: hold PC and IF/ID, bubble into ID/EX
    wire flush;        // taken branch / jump in EX: kill IF/ID and ID/EX
    wire fetch_stop;   // ecall seen: stop fetching new instructions
    wire [31:0] ex_target;

    // ==================================================================
    // IF stage
    // ==================================================================
    reg  [31:0] pc;
    wire [31:0] if_instr;

    imem #(.BASE(RESET_PC), .DEPTH(IMEM_DEPTH), .INIT_FILE(IMEM_FILE)) u_imem (.addr(pc), .instr(if_instr));

    always @(posedge clk) begin
        if (rst)             pc <= RESET_PC;
        else if (flush)      pc <= ex_target;
        else if (stall || fetch_stop) pc <= pc;
        else                 pc <= pc + 32'd4;
    end

    // ---------------- IF/ID register ----------------
    reg  [31:0] d_pc, d_instr;
    reg         d_valid;

    always @(posedge clk) begin
        if (rst || flush || (fetch_stop && !stall)) begin
            d_pc <= 32'd0;  d_instr <= NOP;  d_valid <= 1'b0;
        end else if (!stall) begin
            d_pc <= pc;     d_instr <= if_instr;  d_valid <= 1'b1;
        end
    end

    // ==================================================================
    // ID stage
    // ==================================================================
    wire [4:0] d_rs1 = d_instr[19:15];
    wire [4:0] d_rs2 = d_instr[24:20];
    wire [4:0] d_rd  = d_instr[11:7];

    wire       c_reg_write, c_alu_src_b, c_mem_read, c_mem_write, c_branch, c_jal, c_jalr, c_halt, c_illegal;
    wire [1:0] c_alu_src_a, c_wb_sel;
    wire [3:0] c_alu_ctrl;

    control u_ctrl (
        .instr(d_instr), .reg_write(c_reg_write), .alu_src_a(c_alu_src_a), .alu_src_b(c_alu_src_b),
        .mem_read(c_mem_read), .mem_write(c_mem_write), .wb_sel(c_wb_sel), .branch(c_branch),
        .jal(c_jal), .jalr(c_jalr), .alu_ctrl(c_alu_ctrl), .halt(c_halt), .illegal(c_illegal)
    );

    wire [31:0] d_imm;
    immgen u_imm (.instr(d_instr), .imm(d_imm));

    // register file: written from WB, read in ID
    wire        w_we;
    wire [4:0]  w_rd;
    wire [31:0] w_data;
    wire [31:0] rf_rd1, rf_rd2;

    regfile u_rf (
        .clk(clk), .we(w_we), .rs1(d_rs1), .rs2(d_rs2), .rd(w_rd),
        .wd(w_data), .rd1(rf_rd1), .rd2(rf_rd2),
        .dbg_rs(dbg_rs), .dbg_rd(dbg_rd)
    );

    // WB->ID bypass: the register file is written at the end of this cycle,
    // so a read of the same register in ID must take the new value directly.
    wire [31:0] d_rs1_data = (w_we && w_rd != 5'd0 && w_rd == d_rs1) ? w_data : rf_rd1;
    wire [31:0] d_rs2_data = (w_we && w_rd != 5'd0 && w_rd == d_rs2) ? w_data : rf_rd2;

    // ---------------- ID/EX register ----------------
    reg  [31:0] e_pc, e_rs1_data, e_rs2_data, e_imm;
    reg  [4:0]  e_rs1, e_rs2, e_rd;
    reg  [2:0]  e_funct3;
    reg  [3:0]  e_alu_ctrl;
    reg  [1:0]  e_alu_src_a, e_wb_sel;
    reg         e_alu_src_b, e_reg_write, e_mem_read, e_mem_write;
    reg         e_branch, e_jal, e_jalr, e_halt, e_valid;

    // a bubble is an instruction with every "do something" signal off
    wire bubble_e = rst || flush || stall || !d_valid;

    always @(posedge clk) begin
        e_pc       <= d_pc;        e_imm      <= d_imm;
        e_rs1_data <= d_rs1_data;  e_rs2_data <= d_rs2_data;
        e_rs1      <= d_rs1;       e_rs2      <= d_rs2;       e_rd <= d_rd;
        e_funct3   <= d_instr[14:12];
        e_alu_ctrl <= c_alu_ctrl;  e_alu_src_a <= c_alu_src_a; e_alu_src_b <= c_alu_src_b;
        e_wb_sel   <= c_wb_sel;
        if (bubble_e) begin
            e_reg_write <= 1'b0; e_mem_read <= 1'b0; e_mem_write <= 1'b0;
            e_branch    <= 1'b0; e_jal      <= 1'b0; e_jalr      <= 1'b0;
            e_halt      <= 1'b0; e_valid    <= 1'b0;
        end else begin
            e_reg_write <= c_reg_write; e_mem_read <= c_mem_read; e_mem_write <= c_mem_write;
            e_branch    <= c_branch;    e_jal      <= c_jal;      e_jalr      <= c_jalr;
            e_halt      <= c_halt;      e_valid    <= 1'b1;
        end
    end

    // ==================================================================
    // EX stage
    // ==================================================================
    // EX/MEM and MEM/WB registers are declared here so forwarding can see them
    reg  [31:0] m_alu_y, m_rs2_data, m_pc_plus4;
    reg  [4:0]  m_rd;
    reg  [2:0]  m_funct3;
    reg  [1:0]  m_wb_sel;
    reg         m_reg_write, m_mem_read, m_mem_write, m_halt, m_selfjump, m_valid;

    reg  [31:0] w_alu_y, w_mem_data, w_pc_plus4;
    reg  [4:0]  w_rd_r;
    reg  [1:0]  w_wb_sel;
    reg         w_reg_write, w_halt, w_selfjump, w_valid;

    // value an instruction in MEM will write back (loads are excluded: their
    // data isn't ready yet, which is exactly why load-use stalls exist)
    wire [31:0] m_result = (m_wb_sel == 2'd2) ? m_pc_plus4 : m_alu_y;

    // ---- forwarding unit (COD Figure 4.57) ----
    // 2'b10: from EX/MEM, 2'b01: from MEM/WB, 2'b00: from the ID/EX register
    wire fwd_a_mem = m_reg_write && m_rd != 5'd0 && m_rd == e_rs1;
    wire fwd_b_mem = m_reg_write && m_rd != 5'd0 && m_rd == e_rs2;
    wire fwd_a_wb  = w_we && w_rd != 5'd0 && w_rd == e_rs1;
    wire fwd_b_wb  = w_we && w_rd != 5'd0 && w_rd == e_rs2;

    wire [31:0] e_a_reg = fwd_a_mem ? m_result : fwd_a_wb ? w_data : e_rs1_data;
    wire [31:0] e_b_reg = fwd_b_mem ? m_result : fwd_b_wb ? w_data : e_rs2_data;

    wire [31:0] alu_a = (e_alu_src_a == 2'd1) ? e_pc :
                        (e_alu_src_a == 2'd2) ? 32'd0 : e_a_reg;
    wire [31:0] alu_b = e_alu_src_b ? e_imm : e_b_reg;
    wire [31:0] e_alu_y;

    alu u_alu (.a(alu_a), .b(alu_b), .alu_ctrl(e_alu_ctrl), .y(e_alu_y));

    wire e_take;
    branch_unit u_br (.branch(e_branch), .funct3(e_funct3), .a(e_a_reg), .b(e_b_reg), .take(e_take));

    assign ex_target = e_jalr ? {e_alu_y[31:1], 1'b0} : (e_pc + e_imm);
    wire   e_redirect = e_take | e_jal | e_jalr;
    assign flush      = e_redirect;
    wire   e_selfjump = e_redirect && (ex_target == e_pc);   // "end: j end"

    // ---------------- EX/MEM register ----------------
    always @(posedge clk) begin
        m_alu_y    <= e_alu_y;     m_rs2_data <= e_b_reg;    m_pc_plus4 <= e_pc + 32'd4;
        m_rd       <= e_rd;        m_funct3   <= e_funct3;   m_wb_sel   <= e_wb_sel;
        if (rst || halted) begin
            m_reg_write <= 1'b0; m_mem_read <= 1'b0; m_mem_write <= 1'b0;
            m_halt <= 1'b0; m_selfjump <= 1'b0; m_valid <= 1'b0;
        end else begin
            m_reg_write <= e_reg_write; m_mem_read <= e_mem_read; m_mem_write <= e_mem_write;
            m_halt <= e_halt; m_selfjump <= e_selfjump; m_valid <= e_valid;
        end
    end

    // ==================================================================
    // MEM stage
    // ==================================================================
    wire [31:0] m_mem_data;
    dmem #(.DEPTH(DMEM_DEPTH)) u_dmem (
        .clk(clk), .mem_read(m_mem_read), .mem_write(m_mem_write), .funct3(m_funct3),
        .addr(m_alu_y), .wdata(m_rs2_data), .rdata(m_mem_data)
    );

    // ---------------- MEM/WB register ----------------
    always @(posedge clk) begin
        w_alu_y  <= m_alu_y;   w_mem_data <= m_mem_data;  w_pc_plus4 <= m_pc_plus4;
        w_rd_r   <= m_rd;      w_wb_sel   <= m_wb_sel;
        if (rst || halted) begin
            w_reg_write <= 1'b0; w_halt <= 1'b0; w_selfjump <= 1'b0; w_valid <= 1'b0;
        end else begin
            w_reg_write <= m_reg_write; w_halt <= m_halt; w_selfjump <= m_selfjump; w_valid <= m_valid;
        end
    end

    // ==================================================================
    // WB stage
    // ==================================================================
    assign w_we   = w_reg_write;
    assign w_rd   = w_rd_r;
    assign w_data = (w_wb_sel == 2'd1) ? w_mem_data :
                    (w_wb_sel == 2'd2) ? w_pc_plus4 : w_alu_y;

    // ==================================================================
    // hazard detection unit (COD Figure 4.59)
    // ==================================================================
    // load in EX whose destination is a source of the instruction in ID
    assign stall = e_mem_read && e_rd != 5'd0 && (e_rd == d_rs1 || e_rd == d_rs2) && !flush;

    // ecall: once it is decoded (and not being flushed), stop fetching
    reg halt_pending;
    always @(posedge clk) begin
        if (rst)                          halt_pending <= 1'b0;
        else if (e_halt)                  halt_pending <= 1'b1;   // ecall reached EX: it is real
    end
    assign fetch_stop = (c_halt && d_valid && !flush) || e_halt || halt_pending;

    // finished when ecall or a jump-to-self reaches WB (everything older is done)
    reg halted_r;
    always @(posedge clk) begin
        if (rst)                               halted_r <= 1'b0;
        else if (w_valid && (w_halt || w_selfjump)) halted_r <= 1'b1;
    end
    assign halted = halted_r;
    assign pc_out = pc;

    // ---- performance counters (read by the testbench) ----
    reg [31:0] cycle_count, instret_count;
    always @(posedge clk) begin
        if (rst) begin
            cycle_count <= 0; instret_count <= 0;
        end else if (!halted) begin
            cycle_count   <= cycle_count + 1;
            if (w_valid) instret_count <= instret_count + 1;
        end
    end
endmodule
