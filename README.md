# rv32i-accelerator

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
| M1 | 5-stage pipelined RV32I core | Jan–Mar 2027 | Passes the official `riscv-tests`; hazards and forwarding handled; `riscv-formal` checks pass |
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

**Now (single-cycle core):**

- Self-checking testbench (`tb/tb_core.v`) loads a program, runs it to `ecall` or a jump-to-self, and compares every register with an expected file.
- Golden model: `scripts/iss.py`, a small RV32I instruction-set simulator. It agrees with RARS on the three hand-written programs and produces the expected values for the rest.
- Tests: three programs first run in RARS (ALU, load/store, loop + call), `test_all.s` covering every base instruction, and randomly generated programs (`scripts/gen_random.py`, 50/50 passing).

**Planned:**

- **Unit tests:** cocotb testbenches for each module (ALU, register file, hazard unit, MAC unit)
- **ISA compliance:** official `riscv-tests` suite
- **Formal:** `riscv-formal` checks on the core
- **On hardware:** every milestone is demonstrated on the Tang Nano 20K, not only in simulation

## Repository layout

```
rv32i-accelerator/
├── rtl/         # RV32I core + accelerator (Verilog)
├── tb/          # testbenches
├── sw/tests/    # test programs (.s) with machine code (.hex) and expected registers (.exp)
├── scripts/     # golden-model ISS, random test generator, assembler helper
├── fpga/        # Tang Nano 20K constraints and build scripts (Gowin)
├── docs/        # design notes, diagrams, results
└── README.md
```

## Run it

Install [Icarus Verilog](https://bleyer.org/icarus/) (the Windows installer includes GTKWave), then from the repo folder:

- **Windows:** `run_tests.bat`
- **Linux / WSL:** `make test` (and `make random` with a RISC-V GNU assembler installed)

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
