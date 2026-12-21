// imem.v - instruction memory (read-only, combinational read)
// One 32-bit word per entry. The word index is (addr - BASE) / 4.
// In simulation the testbench loads programs straight into u_imem.mem.
// On the FPGA the program is built into the bitstream through INIT_FILE.
module imem #(
    parameter BASE      = 32'h0040_0000,
    parameter DEPTH     = 4096,              // words (16 KiB)
    parameter INIT_FILE = ""
) (
    input  wire [31:0] addr,
    output wire [31:0] instr
);
    localparam AW = $clog2(DEPTH);

    reg  [31:0] mem [0:DEPTH-1];
    wire [31:0] offset = addr - BASE;

    integer i;
    initial begin
        if (INIT_FILE != "") begin
            $readmemh(INIT_FILE, mem);
        end else begin
            for (i = 0; i < DEPTH; i = i + 1) mem[i] = 32'h0000_0013; // nop (addi x0,x0,0)
        end
    end

    assign instr = mem[offset[AW+1:2]];
endmodule
