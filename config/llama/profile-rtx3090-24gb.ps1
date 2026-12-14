# llama-server settings for a 24GB card (RTX 3090). Measured 2026-12-14 (docs\llama-tuning.md): everything on
# the GPU, llama-server 17.9 GB VRAM with IQ3_XXS / 18.9 GB with IQ3_S, 88-95 tok/s generation, ~2000 tok/s prompt.
@{
    Quant          = 'IQ3_XXS'        # owner's choice (2026-12-14 21:00); IQ3_S: +1 GB VRAM, slightly lower perplexity
    Vision         = $true
    Alias          = 'qwen4-35b-a3b'
    Host           = '127.0.0.1'
    Port           = 8080
    CtxSize        = 196608
    Parallel       = 1
    Batch          = 2048
    UBatch         = 512              # raise to 2048 if experts end up on CPU
    FlashAttn      = 'on'
    CacheTypeK     = 'q8_0'
    CacheTypeV     = 'q8_0'
    Ngl            = $null
    NCpuMoe        = $null            # expected 0 on 24 GB (everything on GPU)
    FitTargetMiB   = 1024
    Threads        = [Math]::Max(4, [int]([Environment]::ProcessorCount / 2))
    ThreadsBatch   = [Math]::Max(4, [int]([Environment]::ProcessorCount / 2))
    Numa           = $null
    CacheRamMiB    = 16384
    ReasoningEffort= 'high'
    SpecType       = $null
    SpecDraftNMax  = 3
    ApiKeyFile     = $null
    ExtraArgs      = @()
}
