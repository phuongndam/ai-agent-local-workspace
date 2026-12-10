# Logs the agent Chrome (CDP 127.0.0.1:9222, profile runtime\chrome-agent-profile) in to one site from
# config\hermes\test-logins.local.env, so an agent can log in with a TEST account without ever seeing it.
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\agent-login.ps1 -List
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\agent-login.ps1 -Site cms
# Safety:
# - The password goes to the page only through the local DevTools connection. It is never printed, never on
#   a command line, never on the clipboard, so it stays out of the agent's context and Hermes' logs.
# - A page is filled only when its origin (scheme://host:port) is exactly the origin of <SITE>_URL. The check
#   runs again inside the page right before filling, so a redirect to another site gets nothing.
# - Plain http is refused except on this machine (localhost, 127.0.0.1, *.localhost).
param(
    [string]$Site,
    [switch]$List,
    [switch]$NoSubmit,
    [string]$Cdp = 'http://127.0.0.1:9222',
    [string]$EnvFile = (Join-Path (Split-Path $PSScriptRoot -Parent) 'config\hermes\test-logins.local.env'),
    [int]$TimeoutSec = 20
)
$ErrorActionPreference = 'Stop'
trap { Write-Output ('FAILED: ' + ($_.Exception.Message -replace '\s+', ' ')); exit 1 }

function Read-Logins([string]$path) {
    if (-not (Test-Path $path)) { throw "no login list at $path (copy config\hermes\test-logins.env.example and fill it in)" }
    $map = [ordered]@{}
    foreach ($line in [IO.File]::ReadAllLines($path, [Text.Encoding]::UTF8)) {
        if ($line -notmatch '^\s*([A-Za-z0-9]+)_(URL|USER|PASSWORD)\s*=(.*)$') { continue }
        $name = $Matches[1].ToLower(); $key = $Matches[2]; $val = $Matches[3].Trim()
        if ($val.Length -ge 2 -and (($val.StartsWith('"') -and $val.EndsWith('"')) -or ($val.StartsWith("'") -and $val.EndsWith("'")))) {
            $val = $val.Substring(1, $val.Length - 2)
        }
        if (-not $map.Contains($name)) { $map[$name] = @{ URL = ''; USER = ''; PASSWORD = '' } }
        $map[$name][$key] = $val
    }
    $map
}

function Get-Origin([string]$url) {
    try { $u = [Uri]$url } catch { return '' }
    if (-not $u.IsAbsoluteUri -or $u.Scheme -notin 'http', 'https') { return '' }
    $u.GetLeftPart([UriPartial]::Authority).ToLower()
}

function Test-LocalHost([string]$url) {
    $h = ([Uri]$url).Host.ToLower()
    $h -eq 'localhost' -or $h -eq '127.0.0.1' -or $h -eq '[::1]' -or $h.EndsWith('.localhost')
}

$logins = Read-Logins $EnvFile

if ($List) {
    if ($logins.Count -eq 0) { Write-Output "no sites in $EnvFile"; exit 0 }
    foreach ($n in $logins.Keys) {
        $e = $logins[$n]
        $ready = if ($e.URL -and $e.PASSWORD) { 'ready' } else { 'not filled in' }
        Write-Output ("{0,-10} {1,-45} user:{2} password:{3}  {4}" -f $n, $e.URL, [bool]$e.USER, [bool]$e.PASSWORD, $ready)
    }
    exit 0
}

if (-not $Site) { throw 'give -Site <name> (see -List)' }
$entry = $logins[$Site.ToLower()]
if (-not $entry) { throw "site '$Site' is not in the login list. Only the owner adds sites (config\hermes\test-logins.local.env)." }
if (-not $entry.URL -or -not $entry.PASSWORD) { throw "site '$Site' has no URL or password yet. Ask the owner to fill it in." }
$want = Get-Origin $entry.URL
if (-not $want) { throw "site '$Site' has an invalid URL" }
if ($want.StartsWith('http://') -and -not (Test-LocalHost $entry.URL)) { throw "refused: $want is plain http on another machine; the password would travel unencrypted" }

# --- Chrome DevTools connection -------------------------------------------------------------------------
# No @(): PowerShell 5.1 emits a JSON array as ONE object, and @() would wrap that array inside another.
try { $tabs = Invoke-RestMethod "$Cdp/json/list" -TimeoutSec 5 }
catch { throw "agent Chrome is not running on $Cdp. Start it with scripts\start-chrome-agent.bat" }

$script:ws = $null
$script:nextId = 0
function Connect-Page([string]$wsUrl) {
    $script:ws = New-Object System.Net.WebSockets.ClientWebSocket
    [void]$script:ws.ConnectAsync([Uri]$wsUrl, [Threading.CancellationToken]::None).GetAwaiter().GetResult()
}
function Invoke-Cdp([string]$method, $params) {
    $script:nextId++
    $id = $script:nextId
    $bytes = [Text.Encoding]::UTF8.GetBytes((@{ id = $id; method = $method; params = $params } | ConvertTo-Json -Depth 8 -Compress))
    $seg = New-Object 'System.ArraySegment[byte]' -ArgumentList (, $bytes)
    [void]$script:ws.SendAsync($seg, [System.Net.WebSockets.WebSocketMessageType]::Text, $true, [Threading.CancellationToken]::None).GetAwaiter().GetResult()
    $buf = New-Object byte[] 65536
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        $ms = New-Object IO.MemoryStream
        do {
            $task = $script:ws.ReceiveAsync((New-Object 'System.ArraySegment[byte]' -ArgumentList (, $buf)), [Threading.CancellationToken]::None)
            if (-not $task.Wait([TimeSpan]::FromSeconds($TimeoutSec))) { throw "no answer from Chrome for ${method}" }
            $ms.Write($buf, 0, $task.Result.Count)
        } while (-not $task.Result.EndOfMessage)
        $msg = [Text.Encoding]::UTF8.GetString($ms.ToArray()) | ConvertFrom-Json
        if ($msg.id -eq $id) {
            if ($msg.error) { throw "Chrome refused ${method}: $($msg.error.message)" }
            return $msg.result
        }
    }
    throw "no answer from Chrome for ${method}"
}
function Invoke-Js([string]$expr) {
    $r = Invoke-Cdp 'Runtime.evaluate' @{ expression = $expr; returnByValue = $true; awaitPromise = $true }
    if ($r.exceptionDetails) { throw "page script failed: $($r.exceptionDetails.text)" }
    $r.result.value
}

$stateJs = @'
(() => {
  const vis = e => !!(e.offsetWidth || e.offsetHeight || e.getClientRects().length);
  const pw = [...document.querySelectorAll('input[type=password]')].filter(vis).length;
  return { origin: location.origin, path: location.pathname, href: location.href, ready: document.readyState, password: pw };
})()
'@
function Get-State {
    try { Invoke-Js $stateJs } catch { $null }   # null while the page is navigating
}
function Wait-LoginForm {
    $end = (Get-Date).AddSeconds($TimeoutSec)
    $completeAt = $null
    while ((Get-Date) -lt $end) {
        $s = Get-State
        if ($s) {
            if ($s.password -gt 0) { return $s }
            if ($s.ready -eq 'complete') {
                if (-not $completeAt) { $completeAt = Get-Date }
                elseif (((Get-Date) - $completeAt).TotalSeconds -ge 5) { return $s }   # loaded, still no form
            }
        }
        Start-Sleep -Milliseconds 400
    }
    Get-State
}

# Only the exact login page (origin + path) is ever filled: other pages of the same site can have password
# fields too (API keys, SMTP, change password). Reuse a tab already on the login page, otherwise open the login
# page in a new tab (never navigate another tab away: the agent may have unsaved work there).
$wantPath = ([Uri]$entry.URL).AbsolutePath
function Get-PagePath([string]$url) { try { ([Uri]$url).AbsolutePath } catch { '' } }
$onSite = @($tabs | Where-Object { $_.type -eq 'page' -and (Get-Origin $_.url) -eq $want })
$page = $onSite | Where-Object { (Get-PagePath $_.url) -eq $wantPath } | Select-Object -First 1
$onLoginPage = [bool]$page
$opened = $false
if (-not $page) {
    $newUrl = "$Cdp/json/new?" + [Uri]::EscapeDataString($entry.URL)
    try { $page = Invoke-RestMethod -Method Put $newUrl -TimeoutSec 10 } catch { $page = Invoke-RestMethod $newUrl -TimeoutSec 10 }
    $opened = $true
}
try { Invoke-RestMethod "$Cdp/json/activate/$($page.id)" -TimeoutSec 5 | Out-Null } catch { }
Connect-Page $page.webSocketDebuggerUrl

$s = Wait-LoginForm
if ((-not $s -or $s.password -eq 0) -and $onLoginPage) {   # a stale login tab: load it again
    Invoke-Cdp 'Page.navigate' @{ url = $entry.URL } | Out-Null
    Start-Sleep -Milliseconds 500
    $s = Wait-LoginForm
}
if (-not $s) { Write-Output "FAILED: the page did not load ($($entry.URL))."; exit 1 }
if ($s.origin -ne $want) { Write-Output "REFUSED: the tab is on $($s.origin), not $want. Nothing was filled."; exit 1 }
if ($s.password -eq 0) { Write-Output "OK: no login form at $($s.href); the agent Chrome is probably logged in already."; exit 0 }
if ($s.path -ne $wantPath) { Write-Output "REFUSED: the login form is at $($s.href), not at $($entry.URL). The owner sets $($Site.ToUpper())_URL to the exact login page. Nothing was filled."; exit 1 }
if ($s.password -gt 1) { Write-Output "REFUSED: $($s.href) has $($s.password) password fields, so it is not a plain login form. Nothing was filled."; exit 1 }

# --- Fill (the values are JSON string literals inside the page script; nothing is printed) ---------------
$fillJs = @'
(async (want, wantPath, user, pass, submit) => {
  if (location.origin !== want || location.pathname !== wantPath) return { ok: false, why: 'not the login page: ' + location.href };
  const vis = e => !!(e.offsetWidth || e.offsetHeight || e.getClientRects().length);
  const pws = [...document.querySelectorAll('input[type=password]')].filter(vis);
  if (pws.length !== 1) return { ok: false, why: pws.length + ' password fields' };
  const pw = pws[0];
  const scope = pw.form || document;
  const fields = [...scope.querySelectorAll('input')].filter(e => e !== pw && vis(e) &&
    /^(text|email|tel|)$/i.test(e.getAttribute('type') || ''));
  const u = fields.find(e => /username|email/i.test(e.autocomplete || '')) ||
            fields.find(e => /user|email|login|account/i.test((e.name || '') + ' ' + (e.id || ''))) ||
            fields.filter(e => e.compareDocumentPosition(pw) & Node.DOCUMENT_POSITION_FOLLOWING).pop();
  const put = (el, v) => {
    el.focus();
    Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set.call(el, v);
    el.dispatchEvent(new Event('input', { bubbles: true }));
    el.dispatchEvent(new Event('change', { bubbles: true }));
  };
  if (user) { if (!u) return { ok: false, why: 'no username field' }; put(u, user); }
  put(pw, pass);
  if (!submit) return { ok: true, submitted: false };
  await new Promise(r => setTimeout(r, 300));
  const form = pw.form;
  const btn = (form || document).querySelector('button[type=submit], input[type=submit]') ||
              (form ? form.querySelector('button:not([type])') : null);
  if (btn && vis(btn)) btn.click();
  else if (form && form.requestSubmit) form.requestSubmit();
  else return { ok: true, submitted: false, why: 'no submit button' };
  return { ok: true, submitted: true };
})(__WANT__, __WANTPATH__, __USER__, __PASS__, __SUBMIT__)
'@
# The password is put in last, so no later replacement can touch it.
$js = $fillJs.Replace('__WANT__', (ConvertTo-Json -InputObject $want))
$js = $js.Replace('__WANTPATH__', (ConvertTo-Json -InputObject $wantPath))
$js = $js.Replace('__SUBMIT__', $(if ($NoSubmit) { 'false' } else { 'true' }))
$js = $js.Replace('__USER__', (ConvertTo-Json -InputObject ([string]$entry.USER)))
$js = $js.Replace('__PASS__', (ConvertTo-Json -InputObject ([string]$entry.PASSWORD)))
try { $r = Invoke-Js $js }
catch {
    if ($_.Exception.Message -match 'context was destroyed|navigated|Cannot find context') { $r = [pscustomobject]@{ ok = $true; submitted = $true } }
    else { Write-Output "FAILED: could not fill the form ($($_.Exception.Message -replace '\s+', ' '))."; exit 1 }
}
$js = $null
if (-not $r.ok) { Write-Output "FAILED: $($r.why). Nothing was submitted."; exit 1 }
if (-not $r.submitted) { Write-Output "FILLED: $Site login form at $($s.href) (not submitted$(if ($r.why) { ': ' + $r.why }))."; exit 0 }

# --- Check the result ------------------------------------------------------------------------------------
$end = (Get-Date).AddSeconds($TimeoutSec)
$after = $null
while ((Get-Date) -lt $end) {
    Start-Sleep -Milliseconds 700
    $after = Get-State
    if ($after -and $after.ready -eq 'complete' -and $after.password -eq 0) { break }
}
if ($after -and $after.password -eq 0) { Write-Output "OK: logged in to $Site; the tab is now at $($after.href)."; exit 0 }
$where = if ($after) { $after.href } else { 'an unknown page' }
Write-Output "FAILED: still on a login form at $where after submitting. Wrong test password, CAPTCHA, or a 2FA/OTP step: ask the owner."
exit 1
