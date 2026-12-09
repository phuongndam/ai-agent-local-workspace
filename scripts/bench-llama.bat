@echo off
rem Measures generation and prompt speed of the running llama-server (start-llama.bat first).
rem Usage: bench-llama.bat [/nopause] [--words 6000]
title Benchmark LLAMA-SERVER
set "HERE=%~dp0"
set "NOPAUSE="
if /i "%~1"=="/nopause" (set "NOPAUSE=1" & shift)
python "%HERE%bench_llama.py" %1 %2 %3 %4
echo.
if not defined NOPAUSE pause
