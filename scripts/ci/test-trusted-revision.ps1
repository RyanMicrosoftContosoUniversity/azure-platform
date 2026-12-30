function Test-TrustedRevision {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$PullRequest,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Reviews,
        [switch]$ReviewsComplete,
        [Parameter(Mandatory)][int]$ExpectedPr,
        [Parameter(Mandatory)][string]$ExpectedCommit,
        [Parameter(Mandatory)][string]$RequiredBase,
        [Parameter(Mandatory)][string[]]$TrustedReviewers,
        [Parameter(Mandatory)][string]$Repository,
        [switch]$AllowMerged
    )
    $denied = [pscustomobject]@{ allowed = $false }
    if (-not $ReviewsComplete -or $ExpectedPr -lt 1 -or $ExpectedCommit -notmatch '^[a-fA-F0-9]{40}$' -or -not $TrustedReviewers.Count) { return $denied }
    $validState=$PullRequest.state -ceq 'open' -or ($AllowMerged -and $PullRequest.state -ceq 'closed' -and $PullRequest.merged -is [bool] -and $PullRequest.merged)
    if ($PullRequest.number -ne $ExpectedPr -or -not $validState -or $PullRequest.head.sha -ine $ExpectedCommit -or $PullRequest.base.ref -cne $RequiredBase -or $PullRequest.base.repo.full_name -ine $Repository -or -not $PullRequest.user.login) { return $denied }
    $latest = @{}
    foreach ($review in @($Reviews | Sort-Object { [long]$_.id })) {
        if (-not $review.id -or -not $review.user.login -or -not $review.state) { return $denied }
        if ($review.state -in @('APPROVED', 'CHANGES_REQUESTED', 'DISMISSED')) { $latest[([string]$review.user.login).ToLowerInvariant()] = $review }
    }
    if (@($latest.Values | Where-Object { $_.state -eq 'CHANGES_REQUESTED' }).Count) { return $denied }
    foreach ($reviewer in $TrustedReviewers) {
        $key = $reviewer.ToLowerInvariant()
        if ($key -eq ([string]$PullRequest.user.login).ToLowerInvariant()) { continue }
        if ($latest.ContainsKey($key) -and $latest[$key].state -eq 'APPROVED' -and $latest[$key].commit_id -ieq $ExpectedCommit) { return [pscustomobject]@{ allowed = $true } }
    }
    $denied
}

function Get-AuthenticatedPullRequestReview {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$')][string]$Repository,
        [Parameter(Mandatory)][ValidateRange(1, 2147483647)][int]$PullRequestNumber,
        [Parameter(Mandatory)][string]$Token
    )
    $headers = @{ Authorization = "Bearer $Token"; Accept = 'application/vnd.github+json'; 'X-GitHub-Api-Version' = '2022-11-28'; 'User-Agent' = 'terraform-foundation-review' }
    $base = "https://api.github.com/repos/$Repository/pulls/$PullRequestNumber"
    $first = Invoke-RestMethod -Method Get -Uri $base -Headers $headers -ErrorAction Stop
    $all = [System.Collections.Generic.List[object]]::new()
    $complete = $false
    for ($page = 1; $page -le 100; $page++) {
        $uri = $base + '/reviews?per_page=100&page=' + $page
        $batch = @(Invoke-RestMethod -Method Get -Uri $uri -Headers $headers -ErrorAction Stop)
        foreach ($review in $batch) { $all.Add($review) }
        if ($batch.Count -lt 100) { $complete = $true; break }
    }
    if (-not $complete) { throw 'Review pagination is incomplete.' }
    $last = Invoke-RestMethod -Method Get -Uri $base -Headers $headers -ErrorAction Stop
    if ($first.head.sha -ine $last.head.sha -or $first.base.ref -cne $last.base.ref -or $first.state -ne $last.state) { throw 'Pull request changed during trust review.' }
    [pscustomobject]@{ PullRequest = $last; Reviews = @($all.ToArray()); ReviewsComplete = $true }
}
