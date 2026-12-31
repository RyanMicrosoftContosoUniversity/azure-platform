$path = Join-Path $PSScriptRoot '..\..\scripts\ci\test-trusted-revision.ps1'
if (Test-Path $path) { . $path }

Describe 'Trusted PR revision' {
    BeforeEach {
        $script:sha='a' * 40
        $script:pr=@{number=12;state='open';head=@{sha=$script:sha};base=@{ref='develop';repo=@{full_name='owner/repo'}};user=@{login='author'}}
        $script:reviews=@(@{id=1;state='APPROVED';commit_id=$script:sha;user=@{login='trusted-reviewer'}})
    }
    It 'allows a trusted reviewer approval for the exact open PR revision and base' {
        (Test-TrustedRevision -PullRequest $script:pr -Reviews $script:reviews -ReviewsComplete -ExpectedPr 12 -ExpectedCommit $script:sha -RequiredBase 'develop' -TrustedReviewers @('trusted-reviewer') -Repository 'owner/repo').allowed | Should Be $true
    }
    It 'rejects stale reviews, untrusted reviewers, changed requests and incomplete evidence' {
        $stale=@(@{id=1;state='APPROVED';commit_id=('b'*40);user=@{login='trusted-reviewer'}})
        $untrusted=@(@{id=1;state='APPROVED';commit_id=$script:sha;user=@{login='stranger'}})
        foreach($reviews in @($stale,$untrusted)) { (Test-TrustedRevision -PullRequest $script:pr -Reviews $reviews -ReviewsComplete -ExpectedPr 12 -ExpectedCommit $script:sha -RequiredBase 'develop' -TrustedReviewers @('trusted-reviewer') -Repository 'owner/repo').allowed | Should Be $false }
        (Test-TrustedRevision -PullRequest $script:pr -Reviews $script:reviews -ExpectedPr 12 -ExpectedCommit $script:sha -RequiredBase 'develop' -TrustedReviewers @('trusted-reviewer') -Repository 'owner/repo').allowed | Should Be $false
        (Test-TrustedRevision -PullRequest $script:pr -Reviews $script:reviews -ReviewsComplete -ExpectedPr 12 -ExpectedCommit ('b'*40) -RequiredBase 'develop' -TrustedReviewers @('trusted-reviewer') -Repository 'owner/repo').allowed | Should Be $false
    }
    It 'rejects an approval superseded by a change request and self-approval' {
        $changes=@($script:reviews[0],@{id=2;state='CHANGES_REQUESTED';commit_id=$script:sha;user=@{login='trusted-reviewer'}})
        (Test-TrustedRevision -PullRequest $script:pr -Reviews $changes -ReviewsComplete -ExpectedPr 12 -ExpectedCommit $script:sha -RequiredBase 'develop' -TrustedReviewers @('trusted-reviewer') -Repository 'owner/repo').allowed | Should Be $false
        $self=@(@{id=1;state='APPROVED';commit_id=$script:sha;user=@{login='author'}})
        (Test-TrustedRevision -PullRequest $script:pr -Reviews $self -ReviewsComplete -ExpectedPr 12 -ExpectedCommit $script:sha -RequiredBase 'develop' -TrustedReviewers @('author') -Repository 'owner/repo').allowed | Should Be $false
    }

    It 'accepts a merged PR only when explicitly requested and the merged flag is a boolean' {
        $script:pr.state='closed';$script:pr.merged=$true
        $args=@{PullRequest=$script:pr;Reviews=$script:reviews;ReviewsComplete=$true;ExpectedPr=12;ExpectedCommit=$script:sha;RequiredBase='develop';TrustedReviewers=@('trusted-reviewer');Repository='owner/repo'}
        (Test-TrustedRevision @args).allowed | Should Be $false
        (Test-TrustedRevision @args -AllowMerged).allowed | Should Be $true
        $script:pr.merged='true'
        (Test-TrustedRevision @args -AllowMerged).allowed | Should Be $false
        $script:pr.merged=$false
        (Test-TrustedRevision @args -AllowMerged).allowed | Should Be $false
    }

    It 'fetches all review pages using authenticated read-only GitHub requests' {
        Mock Invoke-RestMethod {
            param($Method, $Uri, $Headers)
            if ($Method -ne 'Get' -or -not $Headers.Authorization) { throw 'Unexpected request.' }
            if ($Uri -match '/reviews\?') {
                if ($Uri -match 'page=1$') { return (1..100 | ForEach-Object { @{id=$_;state='COMMENTED';user=@{login='observer'}} }) }
                return @(@{id=101;state='APPROVED';commit_id=$script:sha;user=@{login='trusted-reviewer'}})
            }
            $script:pr
        }
        $evidence=Get-AuthenticatedPullRequestReview -Repository 'owner/repo' -PullRequestNumber 12 -Token 'fixture'
        @($evidence.Reviews).Count | Should Be 101
        (Test-TrustedRevision -PullRequest $evidence.PullRequest -Reviews $evidence.Reviews -ReviewsComplete:$evidence.ReviewsComplete -ExpectedPr 12 -ExpectedCommit $script:sha -RequiredBase 'develop' -TrustedReviewers @('trusted-reviewer') -Repository 'owner/repo').allowed | Should Be $true
    }
}
