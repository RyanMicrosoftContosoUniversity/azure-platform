. (Join-Path $PSScriptRoot '..\..\scripts\ci\get-plan-review-authorization.ps1')

Describe 'Authenticated plan review binding' {
    BeforeEach {
        $script:dir=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        [void](New-Item -ItemType Directory -Path $script:dir)
        foreach($name in @('plan.tfplan','plan.txt','baseline.json')) {[IO.File]::WriteAllText((Join-Path $script:dir $name),$name)}
        $script:sha='a'*40
        $script:metadata=@{
            status='generated';artifactKind='deployable';runId='42';prId='5';commit=$script:sha;tree=('b'*40)
            stack='dashboards';environment='production';state='resource-groups/dashboards.tfstate'
            inputIdentity='private-input';inputDigest=('c'*64);context='linux-pinned-v1'
            scopeDigest=('d'*64)
            artifactLocation='azuredevops://Fabric/39/42/dashboard-plan'
            plan='plan.tfplan';rendering='plan.txt';baseline='baseline.json'
            digest=(Get-FileHash (Join-Path $script:dir 'plan.tfplan') -Algorithm SHA256).Hash.ToLowerInvariant()
            renderingDigest=(Get-FileHash (Join-Path $script:dir 'plan.txt') -Algorithm SHA256).Hash.ToLowerInvariant()
            baselineDigest=(Get-FileHash (Join-Path $script:dir 'baseline.json') -Algorithm SHA256).Hash.ToLowerInvariant()
        }
        $script:path=Join-Path $script:dir 'metadata.json'
        [IO.File]::WriteAllText($script:path,($script:metadata|ConvertTo-Json -Compress))
        $script:digest=(Get-FileHash $script:path -Algorithm SHA256).Hash.ToLowerInvariant()
        $script:pr=@{number=5;state='open';merged=$false;head=@{sha=$script:sha};base=@{ref='develop';repo=@{full_name='owner/repo'}};user=@{login='author'}}
        $script:reviews=@(@{id=1;state='APPROVED';commit_id=$script:sha;user=@{login='reviewer'};submitted_at='2026-12-30T12:01:00Z';body="Reviewed plan`nterraform-foundation-plan-sha256: $script:digest"})
        $script:run=@{id=42;definition=@{id=39};project=@{name='Fabric'};status='completed';result='succeeded';finishTime='2026-12-30T12:00:00Z'}
        $script:parameters=@{MetadataPath=$script:path;PullRequest=$script:pr;Reviews=$script:reviews;ReviewsComplete=$true;Run=$script:run;ExpectedPipelineId=39;ExpectedPr=5;ExpectedCommit=$script:sha;RequiredBase='develop';TrustedReviewers=@('reviewer');Repository='owner/repo'}
    }
    It 'binds an authorized review to the completed run and exact artifact bytes' {
        $result=Test-PlanReviewAuthorization @script:parameters
        $result.allowed | Should Be $true
        $result.approval.runId | Should Be '42'
        $result.approval.digest | Should Be $script:metadata.digest
        $result.approval.reviewer | Should Be 'reviewer'
    }
    It 'rejects altered artifacts and wrong run provenance' {
        [IO.File]::AppendAllText((Join-Path $script:dir 'baseline.json'),'changed')
        (Test-PlanReviewAuthorization @script:parameters).allowed | Should Be $false
        [IO.File]::WriteAllText((Join-Path $script:dir 'baseline.json'),'baseline.json')
        $script:run.definition.id=40
        (Test-PlanReviewAuthorization @script:parameters).allowed | Should Be $false
        $script:run.definition.id=39;$script:run.status='inProgress'
        (Test-PlanReviewAuthorization @script:parameters).allowed | Should Be $false
    }
    It 'rejects stale, ambiguous, self and pre-run reviews' {
        $script:reviews[0].submitted_at='2026-12-30T11:59:59Z'
        (Test-PlanReviewAuthorization @script:parameters).allowed | Should Be $false
        $script:reviews[0].submitted_at='2026-12-30T12:01:00Z'
        $script:reviews[0].body+="`nterraform-foundation-plan-sha256: $script:digest"
        (Test-PlanReviewAuthorization @script:parameters).allowed | Should Be $false
        $script:reviews[0].body="terraform-foundation-plan-sha256: $script:digest"
        $script:reviews[0].user.login='author';$script:parameters.TrustedReviewers=@('author')
        (Test-PlanReviewAuthorization @script:parameters).allowed | Should Be $false
        $script:reviews[0].user.login='reviewer';$script:parameters.TrustedReviewers=@('reviewer')
        $script:parameters.Reviews=@($script:reviews[0],@{id=2;state='CHANGES_REQUESTED';commit_id=$script:sha;user=@{login='reviewer'};submitted_at='2026-12-30T12:02:00Z'})
        (Test-PlanReviewAuthorization @script:parameters).allowed | Should Be $false
    }
    It 'requires complete review evidence and explicit merged-state validation' {
        $script:parameters.ReviewsComplete=$false
        (Test-PlanReviewAuthorization @script:parameters).allowed | Should Be $false
        $script:parameters.ReviewsComplete=$true;$script:pr.state='closed';$script:pr.merged=$true
        (Test-PlanReviewAuthorization @script:parameters).allowed | Should Be $false
        $script:parameters.AllowMerged=$true
        (Test-PlanReviewAuthorization @script:parameters).allowed | Should Be $true
    }
    It 'uses the authenticated run and review APIs rather than trusting supplied run data' {
        Mock Invoke-RestMethod {param($Method,$Uri,$Headers) if($Uri -notmatch '/builds/42\?' -or $Headers.Authorization -ne 'Bearer ado-token'){throw 'Unexpected request'}; $script:run}
        Mock Get-AuthenticatedPullRequestReview {[pscustomobject]@{PullRequest=$script:pr;Reviews=$script:reviews;ReviewsComplete=$true}}
        $result=Get-AuthenticatedPlanReviewAuthorization -MetadataPath $script:path -RunId 42 -ExpectedPipelineId 39 -ExpectedPr 5 -ExpectedCommit $script:sha -RequiredBase 'develop' -TrustedReviewers @('reviewer') -Repository 'owner/repo' -GitHubToken 'github-token' -AzureDevOpsToken 'ado-token'
        $result.allowed | Should Be $true
        Assert-MockCalled Invoke-RestMethod -Times 1 -Exactly -Scope It
        Assert-MockCalled Get-AuthenticatedPullRequestReview -Times 1 -Exactly -Scope It
    }
}
