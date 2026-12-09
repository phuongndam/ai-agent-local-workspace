@echo off
chcp 65001 >nul
title HERMES-TEAM status
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0team.ps1" -Action status
echo.
if /i not "%~1"=="/nopause" pause
