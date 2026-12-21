// tb_core.v - self-checking testbench for the RV32I core
// Usage (Icarus):
//   iverilog -g2012 -o sim tb/tb_core.v rtl/*.v                 (single-cycle core)
//   iverilog -g2012 -DPIPELINED -o sim tb/tb_core.v rtl/*.v     (5-stage pipeline)
//   vvp sim +HEX=sw/tests/prog1_alu.hex +EXP=sw/tests/prog1_alu.exp
// +HEX : program as hex words, one per line (RARS "Hexadecimal Text" dump)
// +EXP : expected registers, lines like "@03 00000011" (register 3 = 0x11).
//        Registers not listed are not checked.
// +DATA: optional initial data memory contents (hex words from 0x10010000)
// +VCD : also write a waveform file (open it in GTKWave)
`timescale 1ns/1ps
module tb_core;
    reg clk = 1'b0;
    reg rst = 1'b1;
    always #5 clk = ~clk;                // 100 MHz in simulation

    wire [31:0] pc;
    wire        halted;

`ifdef PIPELINED
    rv32i_pipelined    dut (.clk(clk), .rst(rst), .pc_out(pc), .halted(halted),
                            .dbg_rs(5'd0), .dbg_rd());
`else
    rv32i_single_cycle dut (.clk(clk), .rst(rst), .pc_out(pc), .halted(halted),
                            .dbg_rs(5'd0), .dbg_rd());
`endif

    reg [1023:0] hexfile, expfile, vcdfile, datafile;
    reg [31:0]   exp_regs [0:31];
    reg [31:0]   data_words [0:1023];
    integer i, cycles, errors;

    initial begin
        if (!$value$plusargs("HEX=%s", hexfile)) begin
            $display("ERROR: pass +HEX=<program.hex>");
            $finish;
        end
        $readmemh(hexfile, dut.u_imem.mem);
        if ($value$plusargs("DATA=%s", datafile)) begin
            for (i = 0; i < 1024; i = i + 1) data_words[i] = 32'd0;
            $readmemh(datafile, data_words);
            for (i = 0; i < 1024; i = i + 1) begin      // split words into the byte lanes
                dut.u_dmem.lane0[i] = data_words[i][7:0];
                dut.u_dmem.lane1[i] = data_words[i][15:8];
                dut.u_dmem.lane2[i] = data_words[i][23:16];
                dut.u_dmem.lane3[i] = data_words[i][31:24];
            end
        end

        if ($value$plusargs("VCD=%s", vcdfile)) begin
            $dumpfile(vcdfile);
            $dumpvars(0, tb_core);
        end

        for (i = 0; i < 32; i = i + 1) exp_regs[i] = 32'bx;
        if ($value$plusargs("EXP=%s", expfile)) $readmemh(expfile, exp_regs);

        // hold reset for two cycles, then run
        repeat (2) @(posedge clk);
        rst = 1'b0;

        cycles = 0;
        while (!halted && cycles < 100000) begin
            @(posedge clk);
            cycles = cycles + 1;
        end
        @(negedge clk);

        $display("---- finished after %0d cycles, pc = 0x%08h ----", cycles, pc);
`ifdef PIPELINED
        $display("instructions retired = %0d, cycles = %0d, CPI = %0.2f",
                 dut.instret_count, dut.cycle_count, $itor(dut.cycle_count) / $itor(dut.instret_count));
`endif
        for (i = 0; i < 32; i = i + 1)
            $display("x%-2d = 0x%08h (%0d)", i, dut.u_rf.regs[i], $signed(dut.u_rf.regs[i]));

        errors = 0;
        for (i = 0; i < 32; i = i + 1) begin
            if (exp_regs[i] !== 32'bx && dut.u_rf.regs[i] !== exp_regs[i]) begin
                $display("MISMATCH x%0d: got 0x%08h, expected 0x%08h", i, dut.u_rf.regs[i], exp_regs[i]);
                errors = errors + 1;
            end
        end
        if ($test$plusargs("EXP")) begin
            if (errors == 0) $display("PASS");
            else             $display("FAIL (%0d mismatches)", errors);
        end
        $finish;
    end
endmodule
