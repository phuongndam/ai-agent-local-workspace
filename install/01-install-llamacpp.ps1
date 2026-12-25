# Downloads a prebuilt llama.cpp (Windows, CUDA) release into runtime\llama.cpp\<build>
# and marks it as the current build. Re-runnable; safe to use on other machines.
#
#   powershell -ExecutionPolicy Bypass -File install\01-install-llamacpp.ps1
#   powershell -ExecutionPolicy Bypass -File install\01-install-llamacpp.ps1 -Build b13200
#   powershell -ExecutionPolicy Bypass -File install\01-install-llamacpp.ps1 -Cuda 12.4   # -> runtime\llama.cpp\b13091-cuda124
param(
    [string]$Build = "b13708",      # llama.cpp release tag (Qwen4: >= b12977; tool calls of Muse Glimmer 1.5: >= b13691)
    [string]$Cuda  = "13.5",        # 13.x has no kernels for GTX 10xx (Pascal): use 12.4 to run on such a card
    [switch]$Force
)
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$folder = if ($Cuda -eq "13.5") { $Build } else { "$Build-cuda$($Cuda -replace '\.', '')" }   # builds side by side
$dlDir = Join-Path $root "runtime\downloads\llama.cpp-$folder"
$dest  = Join-Path $root "runtime\llama.cpp\$folder"

$haveCudart = @(Get-ChildItem $dest -Filter "cublas64_*.dll" -ErrorAction SilentlyContinue).Count -gt 0
if ((Test-Path (Join-Path $dest "llama-server.exe")) -and $haveCudart -and -not $Force) {
    Write-Host "llama.cpp $Build already installed at $dest"
} else {
    New-Item -ItemType Directory -Force $dlDir, $dest | Out-Null
    $base = "https://github.com/ggml-org/llama.cpp/releases/download/$Build"
    $files = @("llama-$Build-bin-win-cuda-$Cuda-x64.zip", "cudart-llama-bin-win-cuda-$Cuda-x64.zip")
    foreach ($f in $files) {
        $out = Join-Path $dlDir $f
        Write-Host "Downloading $f ..."
        # --speed-limit/--speed-time abort a stalled transfer; the retry loop resumes it (-C -)
        for ($i = 1; $i -le 5; $i++) {
            & curl.exe -L --fail --retry 3 --speed-limit 50000 --speed-time 30 -C - -o $out "$base/$f"
            if ($LASTEXITCODE -eq 0) { break }
            Write-Host "Download attempt $i failed (code $LASTEXITCODE), retrying..."
        }
        if ($LASTEXITCODE -ne 0) { throw "Download failed: $f" }
        Write-Host "Extracting $f ..."
        Expand-Archive -Path $out -DestinationPath $dest -Force
    }
}
Set-Content -Path (Join-Path $root "runtime\llama.cpp\current.txt") -Value $folder -Encoding ascii
& (Join-Path $dest "llama-server.exe") --version
Write-Host "OK: current llama.cpp build = $folder"
