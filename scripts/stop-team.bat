@echo off
chcp 65001 >nul
rem Stops the Hermes gateway (the model keeps running; use stop-llama.bat or kill-all-ai.bat for that).
title Stop HERMES-TEAM
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0team.ps1" -Action stop
echo.
if /i not "%~1"=="/nopause" pause
