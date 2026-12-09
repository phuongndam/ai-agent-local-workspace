@echo off
chcp 65001 >nul
rem Starts llama-server (if needed) and the Hermes gateway for all 4 agents (Mattermost + kanban).
title Start HERMES-TEAM
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0team.ps1" -Action start
echo.
if /i not "%~1"=="/nopause" pause
