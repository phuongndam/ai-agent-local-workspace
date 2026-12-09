# Installs Hermes Agent (NousResearch) natively on Windows with the official installer.
#   powershell -ExecutionPolicy Bypass -File install\04-install-hermes.ps1
# Installs to <repo>\runtime\hermes (HERMES_HOME) instead of %LOCALAPPDATA%\hermes: apps that run in an MSIX
# container (e.g. the Claude desktop app) write NEW AppData folders into a private copy other programs cannot see.
# No admin needed. No background service at login (start the team with scripts\start-team.bat).
param([ValidateSet('stable', 'main')][string]$Channel = 'stable')
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$rt = Join-Path $root 'runtime'
$env:HERMES_HOME = Join-Path $rt 'hermes'
$env:UV_PYTHON_INSTALL_DIR = Join-Path $rt 'uv\python'
$env:UV_CACHE_DIR = Join-Path $rt 'uv\cache'
[Environment]::SetEnvironmentVariable('HERMES_HOME', $env:HERMES_HOME, 'User')
[Environment]::SetEnvironmentVariable('UV_PYTHON_INSTALL_DIR', $env:UV_PYTHON_INSTALL_DIR, 'User')
$dl = Join-Path $root 'runtime\downloads\hermes'
New-Item -ItemType Directory -Force $dl | Out-Null
$installer = Join-Path $dl 'install.ps1'
Invoke-WebRequest -UseBasicParsing -Uri 'https://raw.githubusercontent.com/NousResearch/hermes-agent/main/scripts/install.ps1' -OutFile $installer
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $installer -NonInteractive -NoGatewayService -Channel $Channel
if ($LASTEXITCODE -ne 0) { throw "Hermes installer failed ($LASTEXITCODE)" }
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'User') + ';' + [Environment]::GetEnvironmentVariable('Path', 'Machine')
hermes --version
Write-Host 'OK: Hermes installed. Next: install\05-setup-agents.ps1'
