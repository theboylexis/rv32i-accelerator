# Makefile - Linux/WSL
#   make test            every program on both cores
#   make riscv-tests     official rv32ui tests on both cores
#   make random          100 random programs on both cores (needs a RISC-V GNU assembler)
#   make wave P=hazards CORE=pipe   waveform for one program
RTL   = $(wildcard rtl/*.v)
TESTS = prog1_alu prog2_mem prog3_loop_call test_all hazards
CORE ?= pipe

sim_single.vvp: tb/tb_core.v $(RTL)
	iverilog -g2012 -Wall -o $@ $^
sim_pipe.vvp: tb/tb_core.v $(RTL)
	iverilog -g2012 -Wall -DPIPELINED -o $@ $^

test: sim_single.vvp sim_pipe.vvp
	@for c in single pipe; do echo "######## $$c"; for p in $(TESTS); do echo "== $$p"; vvp -n sim_$$c.vvp +HEX=sw/tests/$$p.hex +EXP=sw/tests/$$p.exp | grep -E "finished|retired|MISMATCH|PASS|FAIL"; done; done

random: sim_single.vvp sim_pipe.vvp
	@f=0; for s in $$(seq 1 100); do python3 scripts/gen_random.py $$s /tmp/r.s >/dev/null; scripts/asm2hex.sh /tmp/r.s >/dev/null; python3 scripts/iss.py /tmp/r.hex --exp /tmp/r.exp >/dev/null; for c in single pipe; do vvp -n sim_$$c.vvp +HEX=/tmp/r.hex +EXP=/tmp/r.exp | grep -q "^PASS" || { f=$$((f+1)); echo "seed $$s failed on $$c"; }; done; done; echo "$$f failures"

riscv-tests: sim_single.vvp sim_pipe.vvp
	@for c in single pipe; do p=0; f=0; for h in sw/riscv-tests/hex/*.hex; do t=$$(basename $$h .hex); case $$t in *_data) continue;; esac; if vvp -n sim_$$c.vvp +HEX=$$h +DATA=sw/riscv-tests/hex/$${t}_data.hex +EXP=sw/riscv-tests/hex/pass.exp | grep -q "^PASS"; then p=$$((p+1)); else f=$$((f+1)); echo "  FAIL: $$t"; fi; done; echo "$$c core: $$p passed, $$f failed"; done

wave: sim_$(CORE).vvp
	vvp -n sim_$(CORE).vvp +HEX=sw/tests/$(P).hex +VCD=$(P).vcd

clean:
	rm -f *.vvp *.vcd
.PHONY: test random riscv-tests wave clean
