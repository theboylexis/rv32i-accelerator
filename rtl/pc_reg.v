// pc_reg.v - program counter register
// Holds the address of the instruction being executed this cycle.
// RESET_PC matches RARS's default text segment so register values
// (for example return addresses) match the simulator exactly.
module pc_reg #(
    parameter RESET_PC = 32'h0040_0000
) (
    input  wire        clk,
    input  wire        rst,       // synchronous, active high
    input  wire [31:0] pc_next,
    output reg  [31:0] pc
);
    always @(posedge clk) begin
        if (rst) pc <= RESET_PC;
        else     pc <= pc_next;
    end
endmodule
