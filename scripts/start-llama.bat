@echo off
rem Start LLAMA-SERVER (model and settings: config\llama\profile-*.ps1)
title Start LLAMA-SERVER (model and settings: config\llama\profile-*.ps1)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0llama.ps1" -Action start
echo.
if /i not "%~1"=="/nopause" pause
