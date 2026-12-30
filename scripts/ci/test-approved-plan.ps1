function Test-ApprovedPlan {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$PlanPath,
        [Parameter(Mandatory)][string]$RenderingPath,
        [Parameter(Mandatory)]$PlanMetadata,
        [Parameter(Mandatory)]$Approval,
        [Parameter(Mandatory)]$Evidence,
        [Parameter(Mandatory)][string]$RequiredBranch
    )
    $denied = [pscustomobject]@{ allowed = $false }
    if (-not $RequiredBranch -or $PlanMetadata.artifactKind -cne 'deployable' -or $Approval.artifactKind -cne 'deployable' -or $Evidence.artifactKind -cne 'deployable') { return $denied }
    foreach ($pair in @(@($Approval,'authenticated',$true), @($Approval,'approved',$true), @($Approval,'revoked',$false), @($Evidence,'authenticated',$true), @($Evidence,'merged',$true), @($Evidence,'fresh',$true))) {
        if ($pair[0].($pair[1]) -isnot [bool] -or $pair[0].($pair[1]) -ne $pair[2]) { return $denied }
    }
    if ([string]::IsNullOrWhiteSpace([string]$Approval.reviewer)) { return $denied }
    foreach ($field in @('digest','renderingDigest','baselineDigest','runId','prId','commit','tree','stack','environment','state','inputIdentity','inputDigest','context','artifactLocation')) {
        if ([string]::IsNullOrWhiteSpace([string]$PlanMetadata.$field) -or [string]$PlanMetadata.$field -cne [string]$Approval.$field) { return $denied }
    }
    if ($PlanMetadata.scopeDigest -or $Approval.scopeDigest -or $Evidence.scopeDigest) {
        if ($PlanMetadata.scopeDigest -cnotmatch '^[a-f0-9]{64}$' -or $PlanMetadata.scopeDigest -cne $Approval.scopeDigest -or $PlanMetadata.scopeDigest -cne $Evidence.scopeDigest) { return $denied }
    }
    if ($PlanMetadata.digest -cnotmatch '^[a-f0-9]{64}$' -or $PlanMetadata.renderingDigest -cnotmatch '^[a-f0-9]{64}$' -or $PlanMetadata.baselineDigest -cnotmatch '^[a-f0-9]{64}$' -or
        $PlanMetadata.inputDigest -cnotmatch '^[a-f0-9]{64}$' -or $PlanMetadata.commit -cnotmatch '^([a-f0-9]{40}|[a-f0-9]{64})$' -or
        $PlanMetadata.tree -cnotmatch '^([a-f0-9]{40}|[a-f0-9]{64})$' -or [string]$PlanMetadata.runId -notmatch '^[1-9][0-9]*$' -or
        [string]$PlanMetadata.prId -notmatch '^[1-9][0-9]*$' -or $Evidence.targetBranch -cne $RequiredBranch -or
        [string]$Evidence.runId -cne [string]$PlanMetadata.runId -or [string]$Evidence.prId -cne [string]$PlanMetadata.prId -or $Evidence.stack -cne $PlanMetadata.stack -or
        $Evidence.prCommit -cne $PlanMetadata.commit -or $Evidence.promotedTree -cne $PlanMetadata.tree -or
        $Evidence.state -cne $PlanMetadata.state -or $Evidence.environment -cne $PlanMetadata.environment -or
        $Evidence.inputIdentity -cne $PlanMetadata.inputIdentity -or $Evidence.inputDigest -cne $PlanMetadata.inputDigest -or $Evidence.context -cne $PlanMetadata.context -or
        $Evidence.artifactLocation -cne $PlanMetadata.artifactLocation) { return $denied }
    try {
        $actualDigest = (Get-FileHash -LiteralPath $PlanPath -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
        $actualRenderingDigest = (Get-FileHash -LiteralPath $RenderingPath -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
    }
    catch { return $denied }
    [pscustomobject]@{ allowed = ($actualDigest -ceq $PlanMetadata.digest -and $actualRenderingDigest -ceq $PlanMetadata.renderingDigest) }
}
