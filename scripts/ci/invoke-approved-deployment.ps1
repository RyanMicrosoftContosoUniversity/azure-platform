function Invoke-ApprovedDeployment {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Context,
        [Parameter(Mandatory)][scriptblock]$AcquireLock,
        [Parameter(Mandatory)][scriptblock]$Check,
        [Parameter(Mandatory)][scriptblock]$Apply,
        [scriptblock]$WritePendingImport,
        [scriptblock]$VerifyImport,
        [scriptblock]$VerifyArtifact
    )
    foreach ($flag in @('trusted','merged','approved','compatible')) {
        if ($Context.$flag -isnot [bool] -or -not $Context.$flag) { throw 'Deployment context is not authorized.' }
    }
    if ([string]::IsNullOrWhiteSpace([string]$Context.state) -or [string]::IsNullOrWhiteSpace([string]$Context.artifact)) { throw 'Deployment identity is incomplete.' }
    if ($null -ne $Context.import -and $Context.import -isnot [bool]) { throw 'Invalid import indicator.' }
    $isImport = $Context.import -eq $true
    if ($isImport -and (-not $WritePendingImport -or -not $VerifyImport)) { throw 'Import evidence callbacks are required.' }
    $state = [string]$Context.state
    $artifact = [string]$Context.artifact
    $assertContext = {
        foreach ($flag in @('trusted','merged','approved','compatible')) {
            if ($Context.$flag -isnot [bool] -or -not $Context.$flag) { throw 'Deployment authorization changed.' }
        }
        if (($null -ne $Context.import -and $Context.import -isnot [bool]) -or [bool]$Context.import -ne $isImport -or
            $state -cne [string]$Context.state -or $artifact -cne [string]$Context.artifact) { throw 'Deployment target changed.' }
    }
    $lease = & $AcquireLock $Context
    if ($lease -isnot [IDisposable]) { throw 'State lock unavailable.' }
    try {
        & $assertContext
        $checked = & $Check $Context
        if ($checked -isnot [bool] -or -not $checked) { throw 'Deployment checks failed.' }
        & $assertContext
        if ($isImport) {
            $pending = & $WritePendingImport $Context
            if ($pending -isnot [bool] -or -not $pending) { throw 'Pending import evidence could not be persisted.' }
            & $assertContext
        }
        if ($VerifyArtifact) {
            $valid = & $VerifyArtifact $Context
            if ($valid -isnot [bool] -or -not $valid) { throw 'Approved artifact verification failed.' }
            & $assertContext
        }
        & $Apply $artifact
        if ($isImport) {
            & $assertContext
            $verified = & $VerifyImport $Context
            if ($verified -isnot [bool] -or -not $verified) { throw 'Import verification failed; subsequent applies must remain blocked.' }
        }
    } finally { $lease.Dispose() }
}
