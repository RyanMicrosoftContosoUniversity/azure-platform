. (Join-Path $PSScriptRoot 'get-backend-state-fingerprint.ps1')
. (Join-Path $PSScriptRoot 'get-shared-resource-observations.ps1')

function Get-PlanFreshnessObservation {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Key,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Resources,
        [switch]$ScopeComplete,
        [scriptblock]$StorageGet,
        [scriptblock]$ArmGet
    )
    $failed=[pscustomobject]@{complete=$false}
    if (-not $ScopeComplete) { return $failed }
    $state=Get-BackendStateFingerprint -Key $Key -StorageGet $StorageGet
    if (-not $state.available) { return $failed }
    $observed=@()
    if ($Resources.Count) {
        $result=Get-SharedResourceObservations -Resources $Resources -ArmGet $ArmGet
        if (-not $result.readSucceeded) { return $failed }
        $observed=@($result.resources)
    }
    [pscustomobject]@{complete=$true;stateKey=$Key;stateExists=$state.exists;stateLineage=$state.lineage;stateSerial=$state.serial;stateDigest=$state.digest;resources=$observed}
}
