@echo off
rem Stop LLAMA-SERVER gracefully (Ctrl+C, then force)
title Stop LLAMA-SERVER gracefully (Ctrl+C, then force)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0llama.ps1" -Action stop
echo.
if /i not "%~1"=="/nopause" pause
