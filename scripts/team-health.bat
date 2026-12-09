@echo off
chcp 65001 >nul
rem Health report of the local AI team: sessions, errors, llama speed. Usage: team-health.bat [hours]
set "HOURS=%~1"
if "%HOURS%"=="" set "HOURS=24"
if /i "%HOURS%"=="/nopause" set "HOURS=24"
python "%~dp0team_health.py" --hours %HOURS%
if /i not "%~1"=="/nopause" if /i not "%~2"=="/nopause" pause
