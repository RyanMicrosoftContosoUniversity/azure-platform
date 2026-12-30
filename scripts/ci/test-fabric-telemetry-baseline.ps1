function Test-FabricTelemetryBaseline {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$AffectedStack, $Evidence, [AllowEmptyString()][string]$CurrentSourceDigest, [AllowEmptyString()][string]$ExpectedWorkspaceId)
    $denied = [pscustomobject]@{ allowed = $false }
    if ($AffectedStack -isnot [bool]) { return $denied }
    if (-not $AffectedStack) { return [pscustomobject]@{ allowed = $true } }
    if ($null -eq $Evidence) { return $denied }
    if ($ExpectedWorkspaceId -notmatch '(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft\.OperationalInsights/workspaces/Fabric-LAW$' -or
        $CurrentSourceDigest -notmatch '^[a-f0-9]{64}$' -or $Evidence.sourceDigest -cne $CurrentSourceDigest -or
        $Evidence.workspace -ine $ExpectedWorkspaceId) { return $denied }
    foreach ($flag in @('available','verified')) {
        if ($Evidence.$flag -isnot [bool] -or -not $Evidence.$flag) { return $denied }
    }
    if ($Evidence.formerWorkspaceReferenced -isnot [bool] -or $Evidence.formerWorkspaceReferenced) { return $denied }
    [pscustomobject]@{ allowed = $true }
}
