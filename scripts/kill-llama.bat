@echo off
rem KILL all llama.cpp processes now and free VRAM/RAM
title KILL all llama.cpp processes now and free VRAM/RAM
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0llama.ps1" -Action kill
echo.
if /i not "%~1"=="/nopause" pause
