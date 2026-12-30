. (Join-Path $PSScriptRoot 'test-trusted-revision.ps1')

function Test-PlanReviewAuthorization {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$MetadataPath, [Parameter(Mandatory)]$PullRequest,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Reviews, [Parameter(Mandatory)]$ReviewsComplete,
        [Parameter(Mandatory)]$Run, [Parameter(Mandatory)][int]$ExpectedPipelineId,
        [Parameter(Mandatory)][int]$ExpectedPr, [Parameter(Mandatory)][string]$ExpectedCommit,
        [Parameter(Mandatory)][string]$RequiredBase, [Parameter(Mandatory)][string[]]$TrustedReviewers,
        [Parameter(Mandatory)][string]$Repository, [switch]$AllowMerged
    )
    $denied=[pscustomobject]@{allowed=$false}
    try {
        if($ReviewsComplete -isnot [bool] -or -not $ReviewsComplete -or $ExpectedPipelineId -lt 1 -or $ExpectedPr -lt 1 -or
            $ExpectedCommit -cnotmatch '^[a-f0-9]{40}$' -or -not $TrustedReviewers.Count -or
            $PullRequest.number -ne $ExpectedPr -or $PullRequest.head.sha -cne $ExpectedCommit -or
            $PullRequest.base.ref -cne $RequiredBase -or $PullRequest.base.repo.full_name -ine $Repository -or -not $PullRequest.user.login){return $denied}
        if($PullRequest.state -cne 'open' -and -not ($AllowMerged -and $PullRequest.state -ceq 'closed' -and $PullRequest.merged -is [bool] -and $PullRequest.merged)){return $denied}
        $finished=[datetimeoffset]::MinValue
        if($Run.id -lt 1 -or $Run.definition.id -ne $ExpectedPipelineId -or $Run.project.name -cne 'Fabric' -or
            $Run.status -cne 'completed' -or $Run.result -cne 'succeeded' -or
            -not [datetimeoffset]::TryParse([string]$Run.finishTime,[ref]$finished)){return $denied}
        $file=Get-Item -LiteralPath $MetadataPath -Force -ErrorAction Stop
        if($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $file.Length -gt 1MB){return $denied}
        for($item=$file.Directory;$item;$item=$item.Parent){if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){return $denied}}
        $digest=(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
        $metadata=Get-Content -Raw -LiteralPath $file.FullName -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        if((Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -cne $digest -or
            $metadata.status -cne 'generated' -or $metadata.artifactKind -cne 'deployable' -or
            [string]$metadata.runId -cne [string]$Run.id -or [string]$metadata.prId -cne [string]$ExpectedPr -or
            $metadata.commit -cne $ExpectedCommit -or $metadata.tree -cnotmatch '^[a-f0-9]{40}$' -or
            $metadata.artifactLocation -cne "azuredevops://Fabric/$ExpectedPipelineId/$($Run.id)/dashboard-plan"){return $denied}
        foreach($field in @('stack','environment','state','inputIdentity','context')){if([string]::IsNullOrWhiteSpace([string]$metadata.$field)){return $denied}}
        foreach($field in @('digest','renderingDigest','baselineDigest','inputDigest','scopeDigest')){if($metadata.$field -cnotmatch '^[a-f0-9]{64}$'){return $denied}}
        $names=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach($pair in @(@('plan','digest'),@('rendering','renderingDigest'),@('baseline','baselineDigest'))){
            $name=[string]$metadata.($pair[0])
            if(-not $name -or $name -in @('.','..') -or $name -match '[\\/:]' -or $name -ieq $file.Name -or -not $names.Add($name)){return $denied}
            $artifact=Get-Item -LiteralPath (Join-Path $file.DirectoryName $name) -Force -ErrorAction Stop
            if($artifact.PSIsContainer -or ($artifact.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
                (Get-FileHash -LiteralPath $artifact.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -cne $metadata.($pair[1])){return $denied}
        }
        $latest=@{};$ids=[System.Collections.Generic.HashSet[long]]::new()
        foreach($review in $Reviews){
            $id=0L
            if(-not [long]::TryParse([string]$review.id,[ref]$id) -or $id -lt 1 -or -not $ids.Add($id) -or -not $review.user.login -or -not $review.state){return $denied}
            if($review.state -in @('APPROVED','CHANGES_REQUESTED','DISMISSED')){
                $key=([string]$review.user.login).ToLowerInvariant()
                if(-not $latest.ContainsKey($key) -or $id -gt [long]$latest[$key].id){$latest[$key]=$review}
            }
        }
        if(@($latest.Values | Where-Object {$_.state -ceq 'CHANGES_REQUESTED'}).Count){return $denied}
        foreach($reviewer in $TrustedReviewers){
            $key=([string]$reviewer).ToLowerInvariant()
            if($key -eq ([string]$PullRequest.user.login).ToLowerInvariant() -or -not $latest.ContainsKey($key)){continue}
            $review=$latest[$key];$submitted=[datetimeoffset]::MinValue
            if($review.state -cne 'APPROVED' -or $review.commit_id -cne $ExpectedCommit -or $review.body -isnot [string] -or
                -not [datetimeoffset]::TryParse([string]$review.submitted_at,[ref]$submitted) -or $submitted -le $finished){continue}
            $markers=@([regex]::Matches($review.body,'(?m)^terraform-foundation-plan-sha256:.*\r?$'))
            if($markers.Count -ne 1 -or $markers[0].Value.TrimEnd("`r") -cne "terraform-foundation-plan-sha256: $digest"){continue}
            if((Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -cne $digest){return $denied}
            $approval=[ordered]@{authenticated=$true;approved=$true;revoked=$false;reviewer=[string]$review.user.login;artifactKind='deployable'}
            foreach($field in @('digest','renderingDigest','baselineDigest','runId','prId','commit','tree','stack','environment','state','inputIdentity','inputDigest','scopeDigest','context','artifactLocation')){$approval[$field]=[string]$metadata.$field}
            return [pscustomobject]@{allowed=$true;metadataDigest=$digest;approval=[pscustomobject]$approval}
        }
        $denied
    } catch { $denied }
}

function Get-AuthenticatedPlanReviewAuthorization {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$MetadataPath, [Parameter(Mandatory)][int]$RunId,
        [Parameter(Mandatory)][int]$ExpectedPipelineId, [Parameter(Mandatory)][int]$ExpectedPr,
        [Parameter(Mandatory)][string]$ExpectedCommit, [Parameter(Mandatory)][string]$RequiredBase,
        [Parameter(Mandatory)][string[]]$TrustedReviewers, [Parameter(Mandatory)][string]$Repository,
        [Parameter(Mandatory)][string]$GitHubToken, [Parameter(Mandatory)][string]$AzureDevOpsToken,
        [switch]$AllowMerged
    )
    $denied=[pscustomobject]@{allowed=$false}
    try {
        if($RunId -lt 1 -or -not $GitHubToken -or -not $AzureDevOpsToken){return $denied}
        $uri="https://dev.azure.com/Contoso-University/Fabric/_apis/build/builds/$($RunId)?api-version=7.1"
        $run=Invoke-RestMethod -Method Get -Uri $uri -Headers @{Authorization="Bearer $AzureDevOpsToken"} -MaximumRedirection 0 -ErrorAction Stop
        if($run.id -ne $RunId){return $denied}
        $review=Get-AuthenticatedPullRequestReview -Repository $Repository -PullRequestNumber $ExpectedPr -Token $GitHubToken
        Test-PlanReviewAuthorization -MetadataPath $MetadataPath -PullRequest $review.PullRequest -Reviews $review.Reviews -ReviewsComplete $review.ReviewsComplete -Run $run -ExpectedPipelineId $ExpectedPipelineId -ExpectedPr $ExpectedPr -ExpectedCommit $ExpectedCommit -RequiredBase $RequiredBase -TrustedReviewers $TrustedReviewers -Repository $Repository -AllowMerged:$AllowMerged
    } catch { $denied }
}
