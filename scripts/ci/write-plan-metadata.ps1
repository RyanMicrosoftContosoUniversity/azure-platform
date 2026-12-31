function Write-PlanMetadata {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$PlanPath,
        [Parameter(Mandatory)][string]$RenderingPath,
        [Parameter(Mandatory)][string]$BaselinePath,
        [Parameter(Mandatory)][string]$OutputPath,
        [Parameter(Mandatory)][string]$RunId,
        [Parameter(Mandatory)][string]$PrId,
        [Parameter(Mandatory)][string]$Commit,
        [Parameter(Mandatory)][string]$Tree,
        [Parameter(Mandatory)][string]$Stack,
        [Parameter(Mandatory)][string]$Environment,
        [Parameter(Mandatory)][string]$State,
        [Parameter(Mandatory)][string]$InputIdentity,
        [Parameter(Mandatory)][string]$InputDigest,
        [Parameter(Mandatory)][string]$Context,
        [Parameter(Mandatory)][string]$ArtifactLocation,
        [string]$ScopeDigest
    )
    foreach ($value in @($RunId,$PrId,$Stack,$Environment,$State,$InputIdentity,$Context,$ArtifactLocation)) {
        if ([string]::IsNullOrWhiteSpace($value)) { throw 'Incomplete plan metadata.' }
    }
    if ($Commit -cnotmatch '^([a-f0-9]{40}|[a-f0-9]{64})$' -or $Tree -cnotmatch '^([a-f0-9]{40}|[a-f0-9]{64})$' -or $InputDigest -cnotmatch '^[a-f0-9]{64}$' -or $RunId -notmatch '^[1-9][0-9]*$' -or $PrId -notmatch '^[1-9][0-9]*$') { throw 'Invalid plan metadata identity.' }
    if ($PSBoundParameters.ContainsKey('ScopeDigest') -and $ScopeDigest -cnotmatch '^[a-f0-9]{64}$') { throw 'Invalid scope digest.' }
    $outputFullPath=[IO.Path]::GetFullPath($OutputPath)
    $repository=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..')).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
    if ($outputFullPath.StartsWith($repository,[StringComparison]::OrdinalIgnoreCase)) { throw 'Plan metadata must be stored outside the repository.' }
    $directory=Get-Item -LiteralPath ([IO.Path]::GetDirectoryName($outputFullPath)) -ErrorAction Stop
    for ($item=$directory; $item; $item=$item.Parent) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Plan metadata destination must not use a symbolic link.' }
    }
    $planDigest = (Get-FileHash -LiteralPath $PlanPath -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
    $renderingDigest = (Get-FileHash -LiteralPath $RenderingPath -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
    $baselineDigest = (Get-FileHash -LiteralPath $BaselinePath -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
    $record = [ordered]@{
        status='generated'; artifactKind='deployable'; runId=$RunId; prId=$PrId; commit=$Commit; tree=$Tree; stack=$Stack
        environment=$Environment; state=$State; digest=$planDigest; plan=[IO.Path]::GetFileName($PlanPath)
        rendering=[IO.Path]::GetFileName($RenderingPath); renderingDigest=$renderingDigest; baseline=[IO.Path]::GetFileName($BaselinePath); baselineDigest=$baselineDigest
        inputIdentity=$InputIdentity; inputDigest=$InputDigest; context=$Context; artifactLocation=$ArtifactLocation; reviewer=$null; approval=$null
    }
    if ($PSBoundParameters.ContainsKey('ScopeDigest')) { $record.scopeDigest=$ScopeDigest }
    $json = ConvertTo-Json -InputObject $record -Depth 4
    $stream = [IO.File]::Open($outputFullPath, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
    try {
        $writer = [IO.StreamWriter]::new($stream, [Text.UTF8Encoding]::new($false))
        try { $writer.Write($json) } finally { $writer.Dispose() }
    } finally { $stream.Dispose() }
}
