// regfile.v - 32 x 32-bit register file
// Two combinational read ports, one synchronous write port.
// x0 always reads as zero and ignores writes.
// A third read port (dbg_*) lets the FPGA top level show a register on the LEDs.
module regfile (
    input  wire        clk,
    input  wire        we,
    input  wire [4:0]  rs1,
    input  wire [4:0]  rs2,
    input  wire [4:0]  rd,
    input  wire [31:0] wd,
    output wire [31:0] rd1,
    output wire [31:0] rd2,
    input  wire [4:0]  dbg_rs,
    output wire [31:0] dbg_rd
);
    reg [31:0] regs [0:31];

`ifndef SYNTHESIS
    integer i;
    initial for (i = 0; i < 32; i = i + 1) regs[i] = 32'd0;
`endif

    always @(posedge clk) begin
        if (we && rd != 5'd0) regs[rd] <= wd;
    end

    assign rd1    = (rs1    == 5'd0) ? 32'd0 : regs[rs1];
    assign rd2    = (rs2    == 5'd0) ? 32'd0 : regs[rs2];
    assign dbg_rd = (dbg_rs == 5'd0) ? 32'd0 : regs[dbg_rs];
endmodule
