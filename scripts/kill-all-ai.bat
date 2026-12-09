@echo off
rem KILL llama.cpp + Hermes + OpenCode + MCP + agent browsers
title KILL llama.cpp + Hermes + OpenCode + MCP + agent browsers
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0llama.ps1" -Action killall
echo.
if /i not "%~1"=="/nopause" pause
