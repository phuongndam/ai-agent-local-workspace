@echo off
rem LLAMA-SERVER status
title LLAMA-SERVER status
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0llama.ps1" -Action status
echo.
if /i not "%~1"=="/nopause" pause
