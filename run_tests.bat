@echo off
REM run_tests.bat - run every test program on both cores (Windows, Icarus Verilog)
set RTL=rtl\pc_reg.v rtl\imem.v rtl\regfile.v rtl\immgen.v rtl\alu.v rtl\branch_unit.v rtl\control.v rtl\dmem.v rtl\rv32i_single_cycle.v rtl\rv32i_pipelined.v
iverilog -g2012 -o sim_single.vvp tb\tb_core.v %RTL%
if errorlevel 1 exit /b 1
iverilog -g2012 -DPIPELINED -o sim_pipe.vvp tb\tb_core.v %RTL%
if errorlevel 1 exit /b 1
for %%c in (single pipe) do (
    echo.
    echo ######## %%c core ########
    for %%p in (prog1_alu prog2_mem prog3_loop_call test_all hazards) do (
        echo ==== %%p
        vvp -n sim_%%c.vvp +HEX=sw\tests\%%p.hex +EXP=sw\tests\%%p.exp | findstr /R "finished retired MISMATCH PASS FAIL"
    )
)
