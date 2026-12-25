# Dot-sourced by scripts\llama.ps1. Builds the effective llama-server settings for this machine.
function Get-LlamaProfile {
    param([Parameter(Mandatory)][string]$Root)

    $LlamaProfileName = $null
    $LlamaOverrides = $null
    $local = Join-Path $Root 'config\machine.local.ps1'
    if (Test-Path $local) { . $local }

    # The model runs on the NVIDIA card with the most VRAM; a second, smaller card (display, side jobs) is left
    # alone: scripts\llama.ps1 pins llama-server to this card's UUID with CUDA_VISIBLE_DEVICES. With the profile's
    # UseAllGpus, every card is visible, biggest first (CUDA0 = the big card, --fit-target lists margins in that order).
    $gpus = @()
    try {
        $gpus = @(& nvidia-smi --query-gpu=index,uuid,name,memory.total --format=csv,noheader,nounits 2>$null |
            ForEach-Object { $f = "$_" -split ',\s*'; if ($f.Count -ge 4) { [pscustomobject]@{ Index = $f[0]; Uuid = $f[1]; Name = $f[2]; MiB = [int]$f[3] } } } |
            Sort-Object MiB -Descending)
    } catch { }
    $gpu = if ($gpus.Count) { $gpus[0] } else { $null }

    $name = $LlamaProfileName
    if (-not $name) {
        $vram = if ($gpu) { $gpu.MiB } else { 0 }
        if ($vram -ge 23000) { $name = 'rtx3090-24gb' } else { $name = 'rtx4060ti-16gb-muse' }   # Qwen4 on 16 GB: 'rtx4060ti-16gb'
    }
    $file = Join-Path $Root "config\llama\profile-$name.ps1"
    if (-not (Test-Path $file)) { throw "Profile not found: $file" }
    $P = & $file
    $P['Name'] = $name
    if ($gpu) { $P['GpuUuid'] = $gpu.Uuid; $P['GpuName'] = $gpu.Name }
    $P['GpuUuids'] = @($gpus | ForEach-Object { $_.Uuid })
    $P['GpuNames'] = @($gpus | ForEach-Object { $_.Name })
    if ($LlamaOverrides) { foreach ($k in $LlamaOverrides.Keys) { $P[$k] = $LlamaOverrides[$k] } }

    foreach ($k in 'ModelFile', 'Mmproj') { if ($P[$k] -and -not [IO.Path]::IsPathRooted($P[$k])) { $P[$k] = Join-Path $Root $P[$k] } }
    $modelDir = Join-Path $Root 'models\Qwen4-35B-A3B-GSQ-RCO'
    if (-not $P['ModelFile']) { $P['ModelFile'] = Join-Path $modelDir ("Qwen4-35B-A3B-GSQ-RCO-{0}-00001-of-00002.gguf" -f $P.Quant) }
    if ($P.Vision -and -not $P['Mmproj']) { $P['Mmproj'] = Join-Path $modelDir 'mmproj-Qwen4-35B-A3B-BF16.gguf' }
    if ($P.Host -eq '0.0.0.0') { $P['ClientHost'] = '127.0.0.1' } else { $P['ClientHost'] = $P.Host }
    $P['BaseUrl'] = "http://$($P.ClientHost):$($P.Port)"

    $buildFile = Join-Path $Root 'runtime\llama.cpp\current.txt'
    if (Test-Path $buildFile) {
        $build = (Get-Content $buildFile -TotalCount 1).Trim()
        $P['Exe'] = Join-Path $Root "runtime\llama.cpp\$build\llama-server.exe"
        $P['Build'] = $build
    }
    return $P
}
