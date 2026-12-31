. (Join-Path $PSScriptRoot 'get-plan-review-authorization.ps1')
. (Join-Path $PSScriptRoot 'get-merged-revision.ps1')

function Get-DashboardDeploymentEvidence {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$MetadataPath, [Parameter(Mandatory)][int]$RunId,
        [Parameter(Mandatory)][int]$ExpectedPipelineId, [Parameter(Mandatory)][int]$PullRequestNumber,
        [Parameter(Mandatory)][string]$Commit, [Parameter(Mandatory)][string]$RequiredBranch,
        [Parameter(Mandatory)][string]$Environment, [Parameter(Mandatory)][string[]]$TrustedReviewers,
        [Parameter(Mandatory)][string]$Repository, [Parameter(Mandatory)][string]$GitHubToken,
        [Parameter(Mandatory)][string]$AzureDevOpsToken
    )
    $denied=[pscustomobject]@{verified=$false}
    try {
        if($RunId -lt 1 -or $ExpectedPipelineId -lt 1 -or $PullRequestNumber -lt 1 -or
            $Commit -cnotmatch '^[a-f0-9]{40}$' -or -not $Environment -or -not $TrustedReviewers.Count) { return $denied }
        $authorization=Get-AuthenticatedPlanReviewAuthorization -MetadataPath $MetadataPath -RunId $RunId `
            -ExpectedPipelineId $ExpectedPipelineId -ExpectedPr $PullRequestNumber -ExpectedCommit $Commit `
            -RequiredBase $RequiredBranch -TrustedReviewers $TrustedReviewers -Repository $Repository `
            -GitHubToken $GitHubToken -AzureDevOpsToken $AzureDevOpsToken -AllowMerged
        if($authorization.allowed -isnot [bool] -or -not $authorization.allowed -or
            $authorization.metadataDigest -cnotmatch '^[a-f0-9]{64}$' -or
            $authorization.approval.authenticated -isnot [bool] -or -not $authorization.approval.authenticated -or
            $authorization.approval.approved -isnot [bool] -or -not $authorization.approval.approved -or
            $authorization.approval.revoked -isnot [bool] -or $authorization.approval.revoked) { return $denied }
        $metadata=Get-Content -Raw -LiteralPath $MetadataPath -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        if([string]$metadata.runId -cne [string]$RunId -or [string]$metadata.prId -cne [string]$PullRequestNumber -or
            $metadata.commit -cne $Commit -or $metadata.tree -cnotmatch '^[a-f0-9]{40}$' -or
            $metadata.stack -cne 'dashboards' -or $metadata.state -cne 'resource-groups/dashboards.tfstate' -or
            $metadata.environment -cne $Environment -or $metadata.scopeDigest -cnotmatch '^[a-f0-9]{64}$') { return $denied }
        $merge=Get-MergedRevisionEvidence -Repository $Repository -PullRequestNumber $PullRequestNumber `
            -ExpectedCommit $Commit -RequiredBranch $RequiredBranch -Token $GitHubToken
        if($merge.authenticated -isnot [bool] -or -not $merge.authenticated -or $merge.merged -isnot [bool] -or -not $merge.merged -or
            [string]$merge.prId -cne [string]$PullRequestNumber -or $merge.prCommit -cne $Commit -or
            $merge.targetBranch -cne $RequiredBranch -or $merge.promotedTree -cne $metadata.tree -or
            (Get-FileHash -LiteralPath $MetadataPath -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant() -cne $authorization.metadataDigest) { return $denied }
        [pscustomobject]@{verified=$true;metadataDigest=$authorization.metadataDigest;approval=$authorization.approval;merge=$merge}
    } catch { $denied }
}
