// immgen.v - immediate generator
// Rebuilds the sign-extended 32-bit immediate for each instruction format.
// Bit 31 of the instruction is always the sign bit, which is why the
// B and J immediates are scrambled in the encoding.
module immgen (
    input  wire [31:0] instr,
    output reg  [31:0] imm
);
    wire [6:0] opcode = instr[6:0];

    always @(*) begin
        case (opcode)
            7'b0010011,                 // I-type ALU (addi, slli, ...)
            7'b0000011,                 // loads
            7'b1100111:                 // jalr
                imm = {{20{instr[31]}}, instr[31:20]};
            7'b0100011:                 // S-type stores
                imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            7'b1100011:                 // B-type branches
                imm = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
            7'b0110111,                 // lui
            7'b0010111:                 // auipc
                imm = {instr[31:12], 12'b0};
            7'b1101111:                 // jal
                imm = {{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};
            default:
                imm = 32'd0;
        endcase
    end
endmodule
