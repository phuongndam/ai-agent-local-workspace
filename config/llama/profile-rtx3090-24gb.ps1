# llama-server settings for a 24GB card (RTX 3090). NOT YET TESTED on that machine:
# measure with scripts\status-llama.bat after the first start and adjust.
@{
    Quant          = 'IQ3_XXS'        # 14.0 GB on GPU; leaves ~8 GB for KV (192K q8_0 ~2.2 GB) + vision + buffers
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
