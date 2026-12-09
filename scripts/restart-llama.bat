@echo off
rem Restart LLAMA-SERVER
title Restart LLAMA-SERVER
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0llama.ps1" -Action restart
echo.
if /i not "%~1"=="/nopause" pause
