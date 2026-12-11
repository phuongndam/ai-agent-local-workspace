@echo off
rem KILL llama.cpp + Hermes + OpenCode + MCP + agent browsers
title KILL llama.cpp + Hermes + OpenCode + MCP + agent browsers
rem Pause the 24/7 watchdog (start-team.bat resumes it).
type nul > "%~dp0..\runtime\team.paused"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0llama.ps1" -Action killall
echo.
if /i not "%~1"=="/nopause" pause
