param(
    [Parameter(Mandatory)][string]$Repository,
    [Parameter(Mandatory)][int]$PullRequestNumber,
    [Parameter(Mandatory)][string]$ExpectedCommit,
    [Parameter(Mandatory)][string]$RequiredBase,
    [Parameter(Mandatory)][string[]]$TrustedReviewers,
    [switch]$AllowMerged
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'test-trusted-revision.ps1')
$token = $env:GH_REVIEW_TOKEN
if (-not $token) { throw 'Authenticated GitHub review access is unavailable.' }
try {
    $evidence = Get-AuthenticatedPullRequestReview -Repository $Repository -PullRequestNumber $PullRequestNumber -Token $token
    $result = Test-TrustedRevision -PullRequest $evidence.PullRequest -Reviews $evidence.Reviews -ReviewsComplete:$evidence.ReviewsComplete -ExpectedPr $PullRequestNumber -ExpectedCommit $ExpectedCommit -RequiredBase $RequiredBase -TrustedReviewers $TrustedReviewers -Repository $Repository -AllowMerged:$AllowMerged
    if (-not $result.allowed) { throw 'The exact PR revision is not trusted for planning.' }
    Write-Output 'Trusted code review verified for the requested PR revision.'
} finally {
    Remove-Item Env:GH_REVIEW_TOKEN -ErrorAction SilentlyContinue
    $token = $null
}
