@echo off
REM run_riscv_tests.bat - run the official rv32ui riscv-tests on both cores (Windows, Icarus Verilog)
setlocal enabledelayedexpansion
set RTL=rtl\pc_reg.v rtl\imem.v rtl\regfile.v rtl\immgen.v rtl\alu.v rtl\branch_unit.v rtl\control.v rtl\dmem.v rtl\rv32i_single_cycle.v rtl\rv32i_pipelined.v
iverilog -g2012 -o sim_single.vvp tb\tb_core.v %RTL%
if errorlevel 1 exit /b 1
iverilog -g2012 -DPIPELINED -o sim_pipe.vvp tb\tb_core.v %RTL%
if errorlevel 1 exit /b 1
for %%c in (single pipe) do (
    set /a P=0
    set /a F=0
    for %%f in (sw\riscv-tests\hex\*.hex) do (
        echo %%~nf | findstr /E /C:"_data " >nul
        if errorlevel 1 (
            vvp -n sim_%%c.vvp +HEX=%%f +DATA=sw\riscv-tests\hex\%%~nf_data.hex +EXP=sw\riscv-tests\hex\pass.exp | findstr /B "PASS" >nul
            if errorlevel 1 (
                set /a F+=1
                echo   FAIL: %%~nf
            ) else (
                set /a P+=1
            )
        )
    )
    echo %%c core: !P! passed, !F! failed
)
