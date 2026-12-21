// top_tang20k.v - runs the RV32I core on the Sipeed Tang Nano 20K
//
// The core runs a self-checking program from its instruction memory (built
// into the bitstream) at the board's 27 MHz clock. The 6 LEDs show the result:
//   * running            : LED5 blinks (heartbeat)
//   * finished, passed   : all six LEDs on
//   * finished, failed   : LEDs blink the number of the first wrong register
//   * hold select button : LEDs show the low 6 bits of a0 (x10)
// Press the reset button to run the program again.
//
// Parameters (change them in Gowin or here):
//   PIPELINED       1 = 5-stage pipeline, 0 = single-cycle core
//   PROGRAM         hex file built into instruction memory
//   BTN_ACTIVE_HIGH 1 if a pressed button reads 1 (flip it if the core never runs)
module top_tang20k #(
    parameter PIPELINED       = 1,
    parameter PROGRAM         = "selftest_test_all.hex",
    parameter BTN_ACTIVE_HIGH = 1
) (
    input  wire       clk_27mhz,
    input  wire       reset_button,
    input  wire       select_button,
    output wire [5:0] led            // the board's LEDs light when driven low
);
    // ---- buttons: two-flop synchronisers ----
    wire rst_pressed = BTN_ACTIVE_HIGH ? reset_button  : ~reset_button;
    wire sel_pressed = BTN_ACTIVE_HIGH ? select_button : ~select_button;
    reg [1:0] rst_sync = 2'b00, sel_sync = 2'b00;
    always @(posedge clk_27mhz) begin
        rst_sync <= {rst_sync[0], rst_pressed};
        sel_sync <= {sel_sync[0], sel_pressed};
    end
    wire rst_btn = rst_sync[1];
    wire sel_btn = sel_sync[1];

    // ---- power-on reset: hold reset for 255 cycles after configuration ----
    reg [7:0] por_cnt = 8'd0;
    always @(posedge clk_27mhz)
        if (por_cnt != 8'hFF) por_cnt <= por_cnt + 8'd1;
    wire rst = (por_cnt != 8'hFF) | rst_btn;

    // ---- the core ----
    wire        halted;
    wire [31:0] pc, dbg;
    wire [4:0]  dbg_rs = sel_btn ? 5'd10 : 5'd3;   // a0 or gp

    generate
        if (PIPELINED) begin : g_core
            rv32i_pipelined #(.IMEM_FILE(PROGRAM), .IMEM_DEPTH(512), .DMEM_DEPTH(256)) u_core (
                .clk(clk_27mhz), .rst(rst), .pc_out(pc), .halted(halted),
                .dbg_rs(dbg_rs), .dbg_rd(dbg));
        end else begin : g_core
            rv32i_single_cycle #(.IMEM_FILE(PROGRAM), .IMEM_DEPTH(512), .DMEM_DEPTH(256)) u_core (
                .clk(clk_27mhz), .rst(rst), .pc_out(pc), .halted(halted),
                .dbg_rs(dbg_rs), .dbg_rd(dbg));
        end
    endgenerate

    // ---- LED display ----
    reg [24:0] blink = 25'd0;
    always @(posedge clk_27mhz) blink <= blink + 25'd1;

    reg [5:0] led_on;
    always @(*) begin
        if (sel_btn)
            led_on = dbg[5:0];                                  // a0
        else if (!halted)
            led_on = {blink[24], 5'b00000};                     // heartbeat
        else if (dbg == 32'd1)
            led_on = 6'b111111;                                 // pass
        else
            led_on = blink[23] ? dbg[6:1] : 6'b000000;          // fail: register number
    end
    assign led = ~led_on;
endmodule
