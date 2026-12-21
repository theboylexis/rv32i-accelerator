// dmem.v - data memory with byte/halfword/word access
// Stored as four byte-wide lanes (lane 0 = bits 7:0 of each word), each with
// its own write enable. That is how FPGA tools map byte-writable RAM, and it
// keeps sb/sh/sw simple: a store just enables the lanes it touches.
// Loads read the whole word, then pick and extend the right bytes.
// Accesses are assumed aligned. BASE matches RARS's data segment (0x10010000).
module dmem #(
    parameter BASE  = 32'h1001_0000,
    parameter DEPTH = 1024                  // words (4 KiB)
) (
    input  wire        clk,
    input  wire        mem_read,
    input  wire        mem_write,
    input  wire [2:0]  funct3,              // size + sign: lb lh lw lbu lhu / sb sh sw
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output reg  [31:0] rdata
);
    localparam AW = $clog2(DEPTH);

    reg [7:0] lane0 [0:DEPTH-1];
    reg [7:0] lane1 [0:DEPTH-1];
    reg [7:0] lane2 [0:DEPTH-1];
    reg [7:0] lane3 [0:DEPTH-1];

    wire [31:0]   offset   = addr - BASE;
    wire [AW-1:0] idx      = offset[AW+1:2];
    wire [1:0]    byte_off = addr[1:0];
    wire [31:0]   word     = {lane3[idx], lane2[idx], lane1[idx], lane0[idx]};

`ifndef SYNTHESIS
    integer i;
    initial for (i = 0; i < DEPTH; i = i + 1) begin
        lane0[i] = 8'd0; lane1[i] = 8'd0; lane2[i] = 8'd0; lane3[i] = 8'd0;
    end
`endif

    // ---- load path (combinational) ----
    reg [7:0]  b;
    reg [15:0] h;
    always @(*) begin
        case (byte_off)
            2'd0: b = word[7:0];
            2'd1: b = word[15:8];
            2'd2: b = word[23:16];
            default: b = word[31:24];
        endcase
        h = byte_off[1] ? word[31:16] : word[15:0];
        case (funct3)
            3'b000:  rdata = {{24{b[7]}},  b};   // lb
            3'b001:  rdata = {{16{h[15]}}, h};   // lh
            3'b010:  rdata = word;               // lw
            3'b100:  rdata = {24'd0, b};         // lbu
            3'b101:  rdata = {16'd0, h};         // lhu
            default: rdata = word;
        endcase
        if (!mem_read) rdata = 32'd0;
    end

    // ---- store path (synchronous) ----
    // which byte lanes a store writes, and the data lined up with them
    reg [3:0]  be;
    reg [31:0] wd;
    always @(*) begin
        case (funct3[1:0])
            2'b00:   begin be = 4'b0001 << byte_off;            wd = {4{wdata[7:0]}};  end  // sb
            2'b01:   begin be = byte_off[1] ? 4'b1100 : 4'b0011; wd = {2{wdata[15:0]}}; end  // sh
            default: begin be = 4'b1111;                         wd = wdata;            end  // sw
        endcase
        if (!mem_write) be = 4'b0000;
    end

    always @(posedge clk) begin
        if (be[0]) lane0[idx] <= wd[7:0];
        if (be[1]) lane1[idx] <= wd[15:8];
        if (be[2]) lane2[idx] <= wd[23:16];
        if (be[3]) lane3[idx] <= wd[31:24];
    end
endmodule
