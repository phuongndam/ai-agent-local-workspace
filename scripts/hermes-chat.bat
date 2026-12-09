@echo off
chcp 65001 >nul
rem Usage: hermes-chat.bat [lead|coder|researcher|operator]   (default: lead)
set "AGENT=%~1"
if "%AGENT%"=="" set "AGENT=lead"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0team.ps1" -Action chat -Agent %AGENT%
