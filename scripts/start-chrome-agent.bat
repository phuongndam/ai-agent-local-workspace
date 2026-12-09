@echo off
rem Opens a separate Chrome profile that AI agents control via chrome-devtools-mcp (port 9222).
rem Log in to the sites you want agents to use in THIS window; your normal Chrome profile is untouched.
title Chrome for AI agents (CDP 9222)
set "PROFILE=%~dp0..\runtime\chrome-agent-profile"
set "CHROME=%ProgramFiles%\Google\Chrome\Application\chrome.exe"
if not exist "%CHROME%" set "CHROME=%ProgramFiles(x86)%\Google\Chrome\Application\chrome.exe"
if not exist "%CHROME%" set "CHROME=%LocalAppData%\Google\Chrome\Application\chrome.exe"
if not exist "%CHROME%" (echo Chrome not found & pause & exit /b 1)
netstat -ano | findstr /r /c:"127.0.0.1:9222 .*LISTENING" >nul && (echo Agent Chrome is already running on port 9222. & exit /b 0)
start "" "%CHROME%" --remote-debugging-port=9222 --remote-debugging-address=127.0.0.1 --user-data-dir="%PROFILE%" --no-first-run --no-default-browser-check
echo Agent Chrome started (profile: %PROFILE%).
