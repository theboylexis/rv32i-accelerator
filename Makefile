# Makefile - Linux/WSL: `make test` runs every program; `make wave P=prog3_loop_call` writes a VCD
RTL   = $(wildcard rtl/*.v)
TESTS = prog1_alu prog2_mem prog3_loop_call test_all

sim.vvp: tb/tb_core.v $(RTL)
	iverilog -g2012 -Wall -o $@ $^

test: sim.vvp
	@for p in $(TESTS); do echo "== $$p"; vvp -n sim.vvp +HEX=sw/tests/$$p.hex +EXP=sw/tests/$$p.exp | grep -E "finished|MISMATCH|PASS|FAIL"; done

wave: sim.vvp
	vvp -n sim.vvp +HEX=sw/tests/$(P).hex +VCD=$(P).vcd

random: sim.vvp
	@for s in 1 2 3 4 5 6 7 8 9 10; do python3 scripts/gen_random.py $$s /tmp/r.s >/dev/null; scripts/asm2hex.sh /tmp/r.s >/dev/null; python3 scripts/iss.py /tmp/r.hex --exp /tmp/r.exp >/dev/null; vvp -n sim.vvp +HEX=/tmp/r.hex +EXP=/tmp/r.exp | grep -E "^(PASS|FAIL)"; done

clean:
	rm -f sim.vvp *.vcd
.PHONY: test wave random clean
