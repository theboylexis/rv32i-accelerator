// dmem.v - data memory with byte/halfword/word access
// Word-organised storage; loads extract and extend the right bytes,
// stores update only the selected byte lanes. Accesses are assumed aligned.
// BASE matches RARS's default data segment (lui x5, 0x10010).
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

    reg  [31:0] mem [0:DEPTH-1];
    wire [31:0] offset = addr - BASE;
    wire [AW-1:0] idx  = offset[AW+1:2];
    wire [1:0]  byte_off = addr[1:0];
    wire [31:0] word = mem[idx];

    integer i;
    initial for (i = 0; i < DEPTH; i = i + 1) mem[i] = 32'd0;

    // ---- load path (combinational) ----
    reg [7:0]  b;
    reg [15:0] h;
    always @(*) begin
        b = word >> (8 * byte_off);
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
    always @(posedge clk) begin
        if (mem_write) begin
            case (funct3)
                3'b000: case (byte_off)                         // sb
                            2'd0: mem[idx][7:0]   <= wdata[7:0];
                            2'd1: mem[idx][15:8]  <= wdata[7:0];
                            2'd2: mem[idx][23:16] <= wdata[7:0];
                            2'd3: mem[idx][31:24] <= wdata[7:0];
                        endcase
                3'b001: if (byte_off[1]) mem[idx][31:16] <= wdata[15:0];   // sh
                        else             mem[idx][15:0]  <= wdata[15:0];
                default: mem[idx] <= wdata;                                // sw
            endcase
        end
    end
endmodule
