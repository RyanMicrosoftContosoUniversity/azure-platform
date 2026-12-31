. (Join-Path $PSScriptRoot 'test-trusted-revision.ps1')

function Test-PilotReviewAuthorization {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$ManifestPath, [Parameter(Mandatory)]$PullRequest,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Reviews, [Parameter(Mandatory)]$ReviewsComplete,
        [Parameter(Mandatory)][int]$ExpectedPr, [Parameter(Mandatory)][string]$ExpectedCommit,
        [Parameter(Mandatory)][string]$RequiredBase, [Parameter(Mandatory)][string[]]$TrustedReviewers,
        [Parameter(Mandatory)][string]$Repository
    )
    $denied=[pscustomobject]@{allowed=$false}
    try {
        if($ReviewsComplete -isnot [bool] -or -not $ReviewsComplete -or
            -not (Test-TrustedRevision -PullRequest $PullRequest -Reviews $Reviews -ReviewsComplete -ExpectedPr $ExpectedPr -ExpectedCommit $ExpectedCommit -RequiredBase $RequiredBase -TrustedReviewers $TrustedReviewers -Repository $Repository).allowed){return $denied}
        $file=Get-Item -LiteralPath $ManifestPath -ErrorAction Stop
        if($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $file.Length -gt 1MB){return $denied}
        $digest=(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
        $latest=@{}
        foreach($review in @($Reviews | Sort-Object {[long]$_.id})){
            if($review.state -in @('APPROVED','CHANGES_REQUESTED','DISMISSED')){$latest[([string]$review.user.login).ToLowerInvariant()]=$review}
        }
        foreach($reviewer in $TrustedReviewers){
            $key=([string]$reviewer).ToLowerInvariant()
            if($key -eq ([string]$PullRequest.user.login).ToLowerInvariant() -or -not $latest.ContainsKey($key)){continue}
            $review=$latest[$key]
            if($review.state -cne 'APPROVED' -or $review.commit_id -ine $ExpectedCommit -or $review.body -isnot [string]){continue}
            $markers=@([regex]::Matches($review.body,'(?m)^terraform-foundation-review-sha256:.*\r?$'))
            if($markers.Count -eq 1 -and $markers[0].Value.TrimEnd("`r") -ceq "terraform-foundation-review-sha256: $digest"){
                return [pscustomobject]@{allowed=$true;digest=$digest;reviewer=[string]$review.user.login}
            }
        }
        $denied
    } catch { $denied }
}
