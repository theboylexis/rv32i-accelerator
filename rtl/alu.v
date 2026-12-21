// alu.v - arithmetic logic unit
// alu_ctrl = {funct7[5], funct3} for R-type, so the decoder can pass
// those bits straight through. Bit 3 selects sub/sra.
module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [3:0]  alu_ctrl,
    output reg  [31:0] y
);
    localparam ADD  = 4'b0000,
               SUB  = 4'b1000,
               SLL  = 4'b0001,
               SLT  = 4'b0010,
               SLTU = 4'b0011,
               XOR  = 4'b0100,
               SRL  = 4'b0101,
               SRA  = 4'b1101,
               OR   = 4'b0110,
               AND  = 4'b0111;

    wire [4:0] shamt = b[4:0];

    always @(*) begin
        case (alu_ctrl)
            ADD:     y = a + b;
            SUB:     y = a - b;
            SLL:     y = a << shamt;
            SLT:     y = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0;
            SLTU:    y = (a < b) ? 32'd1 : 32'd0;
            XOR:     y = a ^ b;
            SRL:     y = a >> shamt;
            SRA:     y = $signed(a) >>> shamt;
            OR:      y = a | b;
            AND:     y = a & b;
            default: y = 32'd0;
        endcase
    end
endmodule
