@echo off
rem Start LLAMA-SERVER (Qwen4 35B-A3B, 400K ctx, vision)
title Start LLAMA-SERVER (Qwen4 35B-A3B, 400K ctx, vision)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0llama.ps1" -Action start
echo.
if /i not "%~1"=="/nopause" pause
