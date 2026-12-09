# Links the agents to the owner's own projects (MCP servers + tokens) from config\hermes\projects.local.env.
#   powershell -ExecutionPolicy Bypass -File install\07-link-projects.ps1
# Idempotent. Restart the team afterwards (scripts\stop-team.bat, scripts\start-team.bat).
# Notes per project: projects\<name>\README.md
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$src = Join-Path $root 'config\hermes\projects.local.env'
if (-not (Test-Path $src)) { throw "Missing $src. Copy config\hermes\projects.env.example to it and fill it in." }

$v = @{}
foreach ($line in Get-Content $src -Encoding UTF8) {
    if ($line -match '^\s*([A-Z_]+)\s*=\s*(.*)\s*$') { $v[$Matches[1]] = $Matches[2].Trim() }
}
$hermesHome = Join-Path $root 'runtime\hermes'      # HERMES_HOME (see install\04-install-hermes.ps1)

function Get-ProfileHome([string]$name) {
    if ($name -in 'default', 'lead') { return $hermesHome }
    return (Join-Path $hermesHome "profiles\$name")
}

function Set-EnvLines([string]$file, [hashtable]$pairs) {
    $lines = @()
    if (Test-Path $file) { $lines = @(Get-Content $file -Encoding UTF8) }
    foreach ($k in $pairs.Keys) {
        $new = "$k=$($pairs[$k])"
        $idx = -1
        for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match "^\s*#?\s*$k\s*=") { $idx = $i; break } }
        if ($idx -ge 0) { $lines[$idx] = $new } else { $lines += $new }
    }
    [IO.File]::WriteAllLines($file, [string[]]$lines, (New-Object Text.UTF8Encoding $false))
}

# Adds one server block (template file with a top-level mcp_servers: line) to a profile's config.yaml.
function Add-McpServer([string]$cfg, [string]$serverName, [string]$block) {
    $text = Get-Content $cfg -Raw -Encoding UTF8
    if ($text -match "(?m)^  $([regex]::Escape($serverName)):") { return "already has $serverName (left unchanged)" }
    $utf8 = New-Object Text.UTF8Encoding $false
    if ($text -match '(?m)^mcp_servers:\s*$') {
        $entry = ($block -replace '(?s)^mcp_servers:\s*\r?\n', '').TrimEnd() + "`n"
        $text = [regex]::Replace($text, '(?m)^mcp_servers:\s*\r?\n', { param($m) $m.Value + $entry }, 1)
        [IO.File]::WriteAllText($cfg, $text, $utf8)
    } else {
        if (-not $text.EndsWith("`n")) { $block = "`n" + $block }
        [IO.File]::AppendAllText($cfg, $block, $utf8)
    }
    return "added $serverName"
}

# --- Social CMS Scheduler (E:\Dev\CMS\social-cms-scheduler) -------------------------------------
$cmsUrl = if ($v['CMS_MCP_URL']) { $v['CMS_MCP_URL'] } else { 'https://socialcms.v5si.com/api/mcp?profile=lite' }
$cmsToken = $v['CMS_AGENT_TOKEN']
$cmsProfiles = if ($v['CMS_PROFILES']) { $v['CMS_PROFILES'] -split '\s*,\s*' } else { @('default', 'coder', 'researcher', 'content', 'sales') }

if (-not $cmsToken) {
    Write-Host 'social-cms: CMS_AGENT_TOKEN is empty - skipped. Create one in the app: Settings -> Agent access -> New token.' -ForegroundColor Yellow
} else {
    $block = (Get-Content (Join-Path $root 'config\hermes\mcp-social-cms.yaml') -Raw -Encoding UTF8).Replace('{{CMS_MCP_URL}}', $cmsUrl)
    foreach ($p in $cmsProfiles) {
        $home_ = Get-ProfileHome $p
        $cfg = Join-Path $home_ 'config.yaml'
        if (-not (Test-Path $cfg)) { throw "Hermes profile '$p' not found ($cfg). Run install\05-setup-agents.ps1 first." }
        Set-EnvLines (Join-Path $home_ '.env') ([ordered]@{ CMS_AGENT_TOKEN = $cmsToken })
        Write-Host "social-cms -> ${p}: $(Add-McpServer $cfg 'social-cms' $block)" -ForegroundColor Green
    }

    # Quick check that the token is accepted (prints only the HTTP status, never the token).
    $body = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"hermes-link-check","version":"1"}}}'
    $tmp = [IO.Path]::GetTempFileName()
    [IO.File]::WriteAllText($tmp, $body)
    $code = & curl.exe -s -o NUL -w '%{http_code}' -X POST $cmsUrl -H 'Content-Type: application/json' `
        -H 'Accept: application/json, text/event-stream' -H "Authorization: Bearer $cmsToken" -H 'X-Agent-Client: hermes-local' --data-binary "@$tmp"
    Remove-Item $tmp -Force
    if ($code -eq '200') { Write-Host "social-cms: token OK (HTTP 200)" -ForegroundColor Green }
    else { Write-Host "social-cms: server answered HTTP $code (401 = wrong/expired token, 403 = scope or origin)" -ForegroundColor Red }
}

# --- V5 Landing Kit (E:\Website\v5-landing-kit) ----------------------------------------------------
# stdio MCP server inside the V5 repo (mcp\server.mjs): v5_status, v5_run (whitelisted CLI), v5_admin_read.
$v5Root = if ($v['V5_ROOT']) { $v['V5_ROOT'] } else { 'E:\Website\v5-landing-kit' }
$v5Profiles = if ($v['V5_PROFILES']) { $v['V5_PROFILES'] -split '\s*,\s*' } else { @('coder') }
$v5Server = Join-Path $v5Root 'mcp\server.mjs'
if (-not (Test-Path $v5Server)) {
    Write-Host "v5-landing-kit: $v5Server not found - skipped (clone the V5 repo, then run this again)." -ForegroundColor Yellow
} elseif (-not (Test-Path (Join-Path $v5Root 'node_modules\@modelcontextprotocol\sdk'))) {
    Write-Host "v5-landing-kit: run 'npm ci' in $v5Root first (MCP SDK missing) - skipped." -ForegroundColor Yellow
} else {
    $block = (Get-Content (Join-Path $root 'config\hermes\mcp-v5-landing-kit.yaml') -Raw -Encoding UTF8).Replace('{{V5_ROOT}}', ($v5Root -replace '\\', '/'))
    foreach ($p in $v5Profiles) {
        $cfg = Join-Path (Get-ProfileHome $p) 'config.yaml'
        if (-not (Test-Path $cfg)) { throw "Hermes profile '$p' not found ($cfg). Run install\05-setup-agents.ps1 first." }
        Write-Host "v5-landing-kit -> ${p}: $(Add-McpServer $cfg 'v5-landing-kit' $block)" -ForegroundColor Green
    }
}

Write-Host 'Done. Restart the team: scripts\stop-team.bat then scripts\start-team.bat'
