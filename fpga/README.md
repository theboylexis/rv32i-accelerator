# Running the core on the Tang Nano 20K

The top level (`top_tang20k.v`) runs a self-checking program from instruction
memory at 27 MHz and shows the result on the six LEDs.

| LEDs | Meaning |
|---|---|
| All six on | Program finished and every register matched: **pass** |
| Blinking pattern | Failed: the pattern is the number of the first wrong register (binary) |
| Only LED5 blinking | Still running, or held in reset (see "Buttons" below) |
| Hold the select button | Low 6 bits of a0 (x10) |

Press the reset button to run the program again.

## Files

| File | What it is |
|---|---|
| `top_tang20k.v` | Board top level: clock, power-on reset, buttons, LEDs, core |
| `tang_nano_20k.cst` | Pin constraints (clock pin 4, buttons 87/88, LEDs 15-20) |
| `tang20k.sdc` | Timing constraint: 27 MHz clock, so Gowin reports Fmax |
| `selftest_test_all.hex` | Default program: every RV32I instruction, then checks all registers |
| `selftest_hazards.hex` | Pipeline hazard cases, self-checking |

The `.s` files next to them are the sources; `scripts/make_selftest.py` regenerates them.

## Gowin EDA steps

1. **New project:** File → New → FPGA Design Project. Name `rv32i_tang20k`, location `fpga\gowin` inside the repo.
2. **Device:** Series GW2AR, Package QFN88, Speed C8/I7 → part **GW2AR-LV18QN88C8/I7**.
3. **Add files:** right-click the Design pane → Add Files. Add every file in `rtl\`, plus `fpga\top_tang20k.v`, `fpga\tang_nano_20k.cst` and `fpga\tang20k.sdc`.
4. **Program path:** open `top_tang20k.v` and set `PROGRAM` to the full path of the hex file, with forward slashes:
   `parameter PROGRAM = "C:/Users/EVA/Desktop/rv32i-accelerator/fpga/selftest_test_all.hex",`
5. **Settings:** Project → Configuration →
   - Synthesize → General: Top Module/Entity `top_tang20k`, Verilog Language `System Verilog 2017`
   - Place & Route → Dual-Purpose Pin: tick **Use SSPI as regular IO** and **Use MSPI as regular IO** (only needed if Place & Route complains about a pin)
6. **Build:** double-click **Run All** (Synthesize → Place & Route).
7. **Record the numbers:**
   - Place & Route report → Resource Usage Summary: Logic (LUTs), Register (FFs), BSRAM
   - Timing Analysis report → Max Frequency for `clk_27mhz`
8. **Program the board:** Tools → Programmer. Access Mode **SRAM Mode**, Operation **SRAM Program**, file `impl\pnr\rv32i_tang20k.fs` → Program/Configure. (Embedded Flash Mode keeps it after power-off.)
9. **Compare the cores:** set `PIPELINED` to `0` in `top_tang20k.v`, Run All again, and record the same numbers.

## Buttons

If only LED5 keeps blinking, the core is stuck in reset because the button reads the other way round on your board. Set `BTN_ACTIVE_HIGH` to `0` in `top_tang20k.v` and rebuild.

## Checked before reaching the board

- `tb/tb_top.v` simulates this top level with both cores: the program finishes with gp = 1 and all LEDs on.
- Yosys `synth_gowin` synthesises both versions without errors (Gowin EDA's own numbers are the ones to report).
- Breaking the ALU's subtract makes the self-test report register 14, so a real failure shows up on the LEDs.
