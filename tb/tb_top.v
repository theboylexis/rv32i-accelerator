// tb_top.v - checks the FPGA top level: after the self-test the LEDs must all be on (driven low)
`timescale 1ns/1ps
module tb_top;
    reg clk = 0; always #18.5 clk = ~clk;       // 27 MHz
    wire [5:0] led;
    top_tang20k #(.PIPELINED(`CORE), .PROGRAM("fpga/selftest_test_all.hex")) dut (
        .clk_27mhz(clk), .reset_button(1'b0), .select_button(1'b0), .led(led));
    initial begin
        #(37 * 3000);
        $display("halted=%b gp=0x%08h led=%b -> %s", dut.halted, dut.dbg, led, (led == 6'b000000) ? "PASS (all LEDs on)" : "FAIL");
        $finish;
    end
endmodule
