. (Join-Path $PSScriptRoot '..\..\scripts\ci\test-pilot-review-authorization.ps1')

Describe 'Authenticated pilot review binding' {
    BeforeEach {
        $script:manifest=Join-Path $TestDrive ([guid]::NewGuid().ToString('N')+'.json')
        [IO.File]::WriteAllText($script:manifest,'{"synthetic":"review"}')
        $script:digest=(Get-FileHash -LiteralPath $script:manifest -Algorithm SHA256).Hash.ToLowerInvariant()
        $script:sha='a'*40
        $script:pr=@{number=12;state='open';head=@{sha=$script:sha};base=@{ref='develop';repo=@{full_name='owner/repo'}};user=@{login='author'}}
        $script:reviews=@(@{id=1;state='APPROVED';commit_id=$script:sha;user=@{login='reviewer'};body="Pilot ownership review`nterraform-foundation-review-sha256: $script:digest"})
        $script:parameters=@{ManifestPath=$script:manifest;PullRequest=$script:pr;Reviews=$script:reviews;ReviewsComplete=$true;ExpectedPr=12;ExpectedCommit=$script:sha;RequiredBase='develop';TrustedReviewers=@('reviewer');Repository='owner/repo'}
    }
    It 'binds the private review digest to a trusted approval of the exact PR revision' {
        $result=Test-PilotReviewAuthorization @script:parameters
        $result.allowed | Should Be $true
        $result.digest | Should Be $script:digest
        $result.reviewer | Should Be 'reviewer'
    }
    It 'rejects modified manifests, wrong revisions and later changes requested' {
        [IO.File]::WriteAllText($script:manifest,'{"synthetic":"changed"}')
        (Test-PilotReviewAuthorization @script:parameters).allowed | Should Be $false
        [IO.File]::WriteAllText($script:manifest,'{"synthetic":"review"}')
        $script:parameters.ExpectedCommit=('b'*40)
        (Test-PilotReviewAuthorization @script:parameters).allowed | Should Be $false
        $script:parameters.ExpectedCommit=$script:sha
        $script:parameters.Reviews=@($script:reviews[0],@{id=2;state='CHANGES_REQUESTED';commit_id=$script:sha;user=@{login='reviewer'}})
        (Test-PilotReviewAuthorization @script:parameters).allowed | Should Be $false
    }
    It 'rejects self-approval, ambiguous markers and incomplete review evidence' {
        $script:reviews[0].user.login='author';$script:parameters.TrustedReviewers=@('author')
        (Test-PilotReviewAuthorization @script:parameters).allowed | Should Be $false
        $script:reviews[0].user.login='reviewer';$script:parameters.TrustedReviewers=@('reviewer')
        $script:reviews[0].body="terraform-foundation-review-sha256: $script:digest`nterraform-foundation-review-sha256: $('f'*64)"
        (Test-PilotReviewAuthorization @script:parameters).allowed | Should Be $false
        $script:parameters.ReviewsComplete=$false
        (Test-PilotReviewAuthorization @script:parameters).allowed | Should Be $false
    }
}
