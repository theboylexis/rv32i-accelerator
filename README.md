]# rv32i-accelerator

**A RISC-V core with a custom ML accelerator, built and measured on a Tang Nano 20K FPGA.**

> 🚧 **Status:** in progress (started Dec 2026). This README is the project plan; results are filled in as milestones land.

## The question

How much can a small custom instruction-set extension for multiply-accumulate (MAC) speed up quantized neural-network inference on a low-cost FPGA, and what does it cost in area, clock speed and complexity?

The aim is a **measured answer**, not just a working core: speedup, FPGA resource use and maximum clock frequency, compared against the plain RV32I baseline.

## The stack

```
 Quantized model (int8, e.g. MNIST / keyword spotting)
        │
        ▼
 Compiler + runtime   ── lowers layers (conv, dense) to custom instructions
        │
        ▼
 RV32I 5-stage core  +  custom MAC / matrix unit (custom-0 opcode space)
        │
        ▼
 Tang Nano 20K (Gowin GW2AR-18 FPGA)
```

Every layer is built here, from the model down to the RTL, so that the effect of a hardware change can be traced all the way up to the application.

## Roadmap

| # | Milestone | Target | Done when |
|---|-----------|--------|-----------|
| M0 | 8-bit CPU (predecessor) | ✅ 2026 | Runs on the Tang Nano 20K ([FPGA-Synthesizable-8Bit-CPU](https://github.com/theboylexis/FPGA-Synthesizable-8Bit-CPU)) |
| M0.5 | Single-cycle RV32I core | ✅ Dec 2026 | All 37 base instructions; passes the RARS programs, a full-ISA test and 50 random programs against a golden model |
| M1 | 5-stage pipelined RV32I core | 🟡 Passes all 41 official rv32ui riscv-tests and the Tang Nano 20K board self-test (Dec 2026; Fmax 46.4 MHz); riscv-formal next | Passes the official `riscv-tests`; hazards and forwarding handled; `riscv-formal` checks pass |
| M2 | Custom MAC / matrix extension | Mar–Apr 2027 | New instructions in the custom-0 opcode space, with an int8 MAC unit and unit tests |
| M3 | Compiler / runtime | May–Jun 2027 | A quantized model's layers are lowered to the custom instructions and run on the core |
| M4 | Evaluation | Jun–Jul 2027 | Results table below filled in: cycles, speedup, LUT/FF/BSRAM/DSP use, Fmax |
| M5 | ASIC flow (stretch) | Later | Core + accelerator taken through OpenLane to layout |

## Results

*Filled in at M4.*

| Configuration | Cycles / inference | Speedup | LUTs | FFs | BSRAM | DSP | Fmax (MHz) |
|---------------|-------------------:|--------:|-----:|----:|------:|----:|-----------:|
| RV32I baseline | – | 1.0× | – | – | – | – | – |
| RV32I + MAC extension | – | – | – | – | – | – | – |

## Verification

**Now (single-cycle and pipelined cores):**

- Self-checking testbench (`tb/tb_core.v`) loads a program, runs it to `ecall` or a jump-to-self, and compares every register with an expected file.
- Golden model: `scripts/iss.py`, a small RV32I instruction-set simulator. It agrees with RARS on the three hand-written programs and produces the expected values for the rest.
- Tests: three programs first run in RARS (ALU, load/store, loop + call), `test_all.s` covering every base instruction, `hazards.s` targeting forwarding, load-use stalls, branch flushes and jumps, and randomly generated programs with branches and jumps (`scripts/gen_random.py`: 200 seeds, 0 failures on either core).
- The tests catch deliberately injected bugs: turning off forwarding, the load-use stall, the WB→ID bypass or the branch flush each makes at least one test fail.

**ISA compliance:** the official [riscv-tests](https://github.com/riscv-software-src/riscv-tests) rv32ui suite (41 tests: every base instruction, plus `simple`, `ld_st`, `st_ld` and `fence`) passes on both cores. `sw/riscv-tests/env/riscv_test.h` is a minimal environment that replaces the usual CSR-based one: a test passes when it reaches `ecall` with `gp` = 1, and a failure leaves the failing test number in `gp`. `fence_i` (self-modifying code) and `ma_data` (misaligned access) are skipped, as this core supports neither. Prebuilt tests are in `sw/riscv-tests/hex/`; `scripts/build_riscv_tests.sh` rebuilds them.

**Pipeline (`rtl/rv32i_pipelined.v`):** IF/ID/EX/MEM/WB with forwarding from EX/MEM and MEM/WB, a WB→ID register-file bypass, one-cycle load-use stall, branches and jumps resolved in EX (predict not taken, two-instruction flush), and `ecall` draining the pipeline before halting. Cycle and retired-instruction counters report CPI:

| Program | Instructions | Cycles | CPI |
|---|---:|---:|---:|
| prog1_alu | 13 | 17 | 1.31 |
| prog2_mem | 11 | 15 | 1.36 |
| prog3_loop_call | 38 | 64 | 1.68 |
| test_all | 53 | 73 | 1.38 |

Cycles include the 4-cycle pipeline fill; the loop program pays the two-cycle penalty on every taken branch.

**Planned:**

- **Unit tests:** cocotb testbenches for each module (ALU, register file, hazard unit, MAC unit)
- **Formal:** `riscv-formal` checks on the core
- **On hardware:** every milestone is demonstrated on the Tang Nano 20K, not only in simulation

## Repository layout

```
rv32i-accelerator/
├── rtl/         # RV32I core + accelerator (Verilog)
├── tb/          # testbenches
├── sw/tests/    # test programs (.s) with machine code (.hex) and expected registers (.exp)
├── scripts/     # golden-model ISS, random test generator, assembler helper
├── fpga/        # Tang Nano 20K top level, pins, timing, self-test programs (see fpga/README.md)
├── docs/        # design notes, diagrams, results
└── README.md
```

## On the FPGA

`fpga/` runs either core on the Tang Nano 20K with a self-checking program; all six LEDs light when it passes. Steps for Gowin EDA are in [fpga/README.md](fpga/README.md). Both cores pass on the board; measured resource use and Fmax are below.

### Tang Nano 20K results (GW2AR-18, Gowin V1.9.12.03, 27 MHz clock)

| | Single-cycle | Pipelined |
|---|---|---|
| Logic (LUT+ALU+SSRAM) | 2,930 (15%) | 1,939 (10%) |
| Registers | 70 | 494 |
| Block RAM | 1 pROM | 6 SDPB + 1 pROM |
| Fmax | 30.0 MHz | 46.4 MHz |
| Board self-test | PASS | PASS |

Pipelining raises Fmax 1.55×, but net speedup depends on CPI: 1.12× on test_all,
0.92× on the branch-heavy loop (2-cycle branch flush).

## Run it

Install [Icarus Verilog](https://bleyer.org/icarus/) (the Windows installer includes GTKWave), then from the repo folder:

- **Windows:** `run_tests.bat` (project tests on both cores) and `run_riscv_tests.bat` (official riscv-tests on both cores)
- **Linux / WSL:** `make test`, `make riscv-tests`, and `make random` with a RISC-V GNU assembler installed

Each test prints `PASS` or the registers that differ. Add `+VCD=wave.vcd` to a `vvp` command to get a waveform for GTKWave.

New programs: write them in RARS with pseudo-instructions off, dump `.text` as Hexadecimal Text into `sw/tests/`, then run `python scripts/iss.py sw/tests/<name>.hex --exp sw/tests/<name>.exp` for the expected values.

## Tools

Verilog · Gowin EDA · Icarus Verilog / Verilator · GTKWave · cocotb · RISC-V GNU toolchain · riscv-tests · riscv-formal · OpenLane (later)

## References

- *The RISC-V Instruction Set Manual, Volume I: Unprivileged ISA*
- D. Patterson, J. Hennessy, *Computer Organization and Design: RISC-V Edition*
- A. Boutros, A. Arora, V. Betz, "Field-Programmable Gate Array Architecture for Deep Learning: Survey & Future Directions," 2024

## Author

**Alex Marfo Appiah (Lexis)**, Computer Engineering, KNUST, Ghana
Interests: computer architecture, hardware accelerators, embedded systems