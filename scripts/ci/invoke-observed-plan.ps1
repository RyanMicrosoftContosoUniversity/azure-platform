. (Join-Path $PSScriptRoot 'test-plan-freshness.ps1')
. (Join-Path $PSScriptRoot 'read-terraform-plan.ps1')

function Invoke-ObservedPlan {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Root,
        [Parameter(Mandatory)][string]$PlanPath,
        [Parameter(Mandatory)][string]$BaselinePath,
        [Parameter(Mandatory)][string]$StateKey,
        [Parameter(Mandatory)][scriptblock]$Observe,
        [Parameter(Mandatory)][scriptblock]$Generate
    )
    $repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..')).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
    $planFile=[IO.Path]::GetFullPath($PlanPath);$baselineFile=[IO.Path]::GetFullPath($BaselinePath)
    if ($planFile -ieq $baselineFile) { throw 'Plan and baseline outputs must be distinct.' }
    foreach($path in @($planFile,$baselineFile)) {
        if ($path.StartsWith($repo,[StringComparison]::OrdinalIgnoreCase) -or (Test-Path -LiteralPath $path)) { throw 'Plan output is not a new protected path.' }
        for($item=Get-Item -LiteralPath ([IO.Path]::GetDirectoryName($path)) -ErrorAction Stop; $item; $item=$item.Parent) {
            if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Plan output must not use a symbolic link.' }
        }
    }
    $first=& $Observe
    if ($first.complete -isnot [bool] -or -not $first.complete -or $first.stateKey -cne $StateKey) { throw 'Initial observation is incomplete.' }
    $snapshot=ConvertFrom-Json -InputObject (ConvertTo-Json -InputObject $first -Depth 100 -Compress) -AsHashtable -Depth 100 -ErrorAction Stop
    $generated=& $Generate $planFile
    if ($generated -isnot [bool] -or -not $generated -or -not (Test-Path -LiteralPath $planFile -PathType Leaf)) { throw 'Plan generation failed.' }
    if ((Get-Item -LiteralPath $planFile -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Plan output must not be a symbolic link.' }
    $digest=(Get-FileHash -LiteralPath $planFile -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
    $plan=Read-TerraformPlan -Root $Root -PlanPath $planFile -ExpectedDigest $digest
    $last=& $Observe
    $snapshot.planDigest=$digest
    if (-not (Test-PlanFreshness -ApprovedBaseline $snapshot -CurrentObservation $last -PlanDigest $digest -StateKey $StateKey).allowed -or
        -not (Test-PlanFreshnessCoverage -Plan $plan -Baseline $snapshot).allowed -or
        (Get-FileHash -LiteralPath $planFile -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant() -cne $digest) { throw 'Plan baseline could not be established.' }
    $json=ConvertTo-Json -InputObject $snapshot -Depth 100 -Compress
    $stream=[IO.File]::Open($baselineFile,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try { $writer=[IO.StreamWriter]::new($stream,[Text.UTF8Encoding]::new($false));try { $writer.Write($json) } finally { $writer.Dispose() } }
    finally { $stream.Dispose() }
}
