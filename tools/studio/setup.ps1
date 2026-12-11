# One-time setup of the studio (everything stays under F:\AI-local-workspace, nothing system-wide):
#   powershell -ExecutionPolicy Bypass -File tools\studio\setup.ps1
# - node_modules: playwright-core (drives the installed Google Chrome) + three.js
# - audio\.venv: Python 3.12 with kokoro-onnx, soundfile, numpy
# - audio\models: Kokoro-82M fp32 model + voices (about 340 MB, GitHub release of thewh1teagle/kokoro-onnx)
$ErrorActionPreference = 'Continue'   # npm / uv write notices to stderr; exit codes are checked instead
$studio = $PSScriptRoot
$root = Split-Path (Split-Path $studio -Parent) -Parent
$env:npm_config_cache = Join-Path $root 'runtime\cache\npm'
$env:UV_CACHE_DIR = Join-Path $root 'runtime\cache\uv'
$env:UV_PYTHON_INSTALL_DIR = Join-Path $root 'runtime\uv\python'
$uv = @((Get-Command uv -ErrorAction SilentlyContinue).Source, (Join-Path $root 'runtime\hermes\tools\uv-0.13.5-win32-x64\uv.exe')) |
    Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
if (-not $uv) { throw 'uv not found' }

Write-Host '1/3 npm packages' -ForegroundColor Cyan
Push-Location $studio
try { & npm install --no-audit --no-fund 2>&1 | ForEach-Object { "$_" } | Select-Object -Last 2; if ($LASTEXITCODE -ne 0) { throw 'npm install failed' } } finally { Pop-Location }

Write-Host '2/3 Python venv for audio' -ForegroundColor Cyan
$venv = Join-Path $studio 'audio\.venv'
if (-not (Test-Path (Join-Path $venv 'Scripts\python.exe'))) { & $uv venv --python 3.12 $venv 2>&1 | Select-Object -Last 1 }
& $uv pip install --python (Join-Path $venv 'Scripts\python.exe') kokoro-onnx soundfile numpy 2>&1 | ForEach-Object { "$_" } | Select-Object -Last 2
if ($LASTEXITCODE -ne 0) { throw 'pip install failed' }

Write-Host '3/3 Kokoro model files' -ForegroundColor Cyan
$models = Join-Path $studio 'audio\models'
New-Item -ItemType Directory -Force $models | Out-Null
$base = 'https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0'
foreach ($f in 'kokoro-v1.0.onnx', 'voices-v1.0.bin') {
    $dst = Join-Path $models $f
    if ((Test-Path $dst) -and (Get-Item $dst).Length -gt 1MB) { Write-Host "  $f already there"; continue }
    Write-Host "  downloading $f ..."
    & curl.exe -L --fail --silent --show-error -o $dst "$base/$f"
    if ($LASTEXITCODE -ne 0) { throw "download failed: $f" }
    Write-Host ("  {0}: {1:N0} MB" -f $f, ((Get-Item $dst).Length / 1MB))
}
Write-Host 'OK: studio ready. Test: see tools\studio\README.md (Kiem tra nhanh).' -ForegroundColor Green
