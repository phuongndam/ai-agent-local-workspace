@echo off
rem Stop LLAMA-SERVER gracefully (Ctrl+C, then force)
title Stop LLAMA-SERVER gracefully (Ctrl+C, then force)
rem Pause the 24/7 watchdog (start-team.bat resumes it).
type nul > "%~dp0..\runtime\team.paused"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0llama.ps1" -Action stop
echo.
if /i not "%~1"=="/nopause" pause
