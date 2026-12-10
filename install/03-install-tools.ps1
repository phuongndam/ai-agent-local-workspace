# Installs OpenCode and the MCP servers the agents use, then writes OpenCode's global config.
#   powershell -ExecutionPolicy Bypass -File install\03-install-tools.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

function Add-UserPath([string]$dir) {
    $p = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (($p -split ';') -notcontains $dir) { [Environment]::SetEnvironmentVariable('Path', ($p.TrimEnd(';') + ';' + $dir), 'User') }
    if (($env:Path -split ';') -notcontains $dir) { $env:Path = "$dir;$env:Path" }
}

# 1. uv / uvx (Python tool runner used by Windows-MCP and the HF downloader)
if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
    py -3.14 -m pip install --user --upgrade uv
}
Add-UserPath (Join-Path $env:APPDATA 'Python\Python314\Scripts')
Add-UserPath (Join-Path $env:USERPROFILE '.local\bin')     # uv tool shims

# 2. OpenCode v2 (official package, github.com/anomalyco/opencode)
#    npm tools for the agents go to <repo>\runtime\npm, not %APPDATA%\npm: C: is for Windows and the owner's
#    main software, the AI drive holds everything AI. scripts\team.ps1 puts runtime\npm first on PATH.
$npmPrefix = Join-Path $root 'runtime\npm'
New-Item -ItemType Directory -Force $npmPrefix | Out-Null
$env:npm_config_cache = Join-Path $root 'runtime\cache\npm'
Add-UserPath $npmPrefix
npm install -g --prefix $npmPrefix @opencode/cli@latest
if ($LASTEXITCODE -ne 0) { throw 'OpenCode install failed' }

# 3. MCP servers, pre-installed so agents start them fast.
#    uv tools live in <repo>\runtime\uv, not AppData (see install\04-install-hermes.ps1 for why).
$env:UV_TOOL_DIR = Join-Path $root 'runtime\uv\tools'
$env:UV_PYTHON_INSTALL_DIR = Join-Path $root 'runtime\uv\python'
[Environment]::SetEnvironmentVariable('UV_TOOL_DIR', $env:UV_TOOL_DIR, 'User')
[Environment]::SetEnvironmentVariable('UV_PYTHON_INSTALL_DIR', $env:UV_PYTHON_INSTALL_DIR, 'User')
uv tool install --force --upgrade windows-mcp               # real mouse/keyboard + UI tree of any Windows app
if ($LASTEXITCODE -ne 0) { throw 'windows-mcp install failed' }
npm install -g --prefix $npmPrefix @playwright/mcp@latest chrome-devtools-mcp@latest
if ($LASTEXITCODE -ne 0) { throw 'MCP npm install failed' }

# 4. Playwright MCP drives the installed Google Chrome with its own profile (runtime\playwright-profile),
#    so no extra browser download is needed.

# 5. OpenCode global config -> local llama.cpp + MCP servers
$ocDir = Join-Path $env:USERPROFILE '.config\opencode'
New-Item -ItemType Directory -Force $ocDir | Out-Null
$target = Join-Path $ocDir 'opencode.json'
if (Test-Path $target) { Copy-Item $target "$target.bak-$(Get-Date -Format yyyyMMddHHmmss)" }
Copy-Item (Join-Path $root 'config\opencode\opencode.json') $target -Force
Write-Host "OpenCode config written to $target"

opencode --version
windows-mcp --help | Select-Object -First 3
Write-Host 'OK: tools installed'
