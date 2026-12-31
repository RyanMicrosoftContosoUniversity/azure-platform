$path = Join-Path $PSScriptRoot '..\..\scripts\ci\test-approved-plan.ps1'
if (Test-Path $path) { . $path }

Describe 'Approved plan verification' {
    BeforeEach {
        $script:planFile = Join-Path $TestDrive 'approved.tfplan'
        [IO.File]::WriteAllText($script:planFile, 'fixture plan')
        $script:renderingFile = Join-Path $TestDrive 'approved.txt'
        [IO.File]::WriteAllText($script:renderingFile, 'fixture rendering')
        $script:digest = (Get-FileHash -LiteralPath $script:planFile -Algorithm SHA256).Hash.ToLowerInvariant()
        $script:renderingDigest = (Get-FileHash -LiteralPath $script:renderingFile -Algorithm SHA256).Hash.ToLowerInvariant()
        $script:plan = @{ artifactKind='deployable'; digest = $script:digest; renderingDigest=$script:renderingDigest; runId = '42'; prId = '5'; commit = ('a'*40); tree = ('b'*40); stack = 'pilot'; environment = 'production'; state = 'pilot-key'; inputIdentity='private-input'; inputDigest = ('c'*64); context = 'context-a'; artifactLocation='protected/run-42' }
        $script:approval = @{ artifactKind='deployable'; digest = $script:digest; renderingDigest=$script:renderingDigest; runId = '42'; prId = '5'; commit = ('a'*40); tree = ('b'*40); stack = 'pilot'; environment = 'production'; state = 'pilot-key'; inputIdentity='private-input'; inputDigest = ('c'*64); context = 'context-a'; artifactLocation='protected/run-42'; reviewer='authorized-reviewer'; authenticated=$true; approved = $true; revoked = $false }
        $script:plan.baselineDigest=('e'*64);$script:approval.baselineDigest=('e'*64)
        $script:evidence = @{ artifactKind='deployable'; authenticated = $true; merged = $true; runId='42'; prId='5'; stack='pilot'; targetBranch = 'develop'; prCommit = ('a'*40); promotedTree = ('b'*40); state = 'pilot-key'; environment = 'production'; inputIdentity='private-input'; inputDigest = ('c'*64); context = 'context-a'; artifactLocation='protected/run-42'; fresh = $true }
    }

    It 'accepts the exact approved plan and authenticated matching merge' {
        (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $script:plan -Approval $script:approval -Evidence $script:evidence -RequiredBranch 'develop').allowed | Should Be $true
    }

    It 'rejects unmerged, wrongly merged, changed or unauthenticated evidence' {
        foreach ($change in @(@{ authenticated = $false }, @{ merged = $false }, @{ runId='43' }, @{ prId='6' }, @{ stack='other' }, @{ targetBranch = 'main' }, @{ prCommit = 'commit-b' }, @{ promotedTree = 'tree-b' })) {
            $evidence = $script:evidence.Clone(); foreach($key in $change.Keys){$evidence[$key] = $change[$key]}
            (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $script:plan -Approval $script:approval -Evidence $evidence -RequiredBranch 'develop').allowed | Should Be $false
        }
    }

    It 'rejects stale state, drift, wrong target, input and incompatible execution context' {
        foreach ($change in @(@{ fresh = $false }, @{ state = 'other' }, @{ environment = 'other' }, @{ inputIdentity = 'other' }, @{ inputDigest = 'other' }, @{ context = 'other' })) {
            $evidence = $script:evidence.Clone(); foreach($key in $change.Keys){$evidence[$key] = $change[$key]}
            (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $script:plan -Approval $script:approval -Evidence $evidence -RequiredBranch 'develop').allowed | Should Be $false
        }
    }

    It 'rejects missing or revoked approval and tampered artifacts' {
        $revoked = $script:approval.Clone(); $revoked.revoked = $true
        (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $script:plan -Approval $revoked -Evidence $script:evidence -RequiredBranch 'develop').allowed | Should Be $false
        $changedRendering = $script:approval.Clone(); $changedRendering.renderingDigest='0'*64
        (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $script:plan -Approval $changedRendering -Evidence $script:evidence -RequiredBranch 'develop').allowed | Should Be $false
        $changedBaseline = $script:approval.Clone(); $changedBaseline.baselineDigest='0'*64
        (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $script:plan -Approval $changedBaseline -Evidence $script:evidence -RequiredBranch 'develop').allowed | Should Be $false
        (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $script:plan -Approval @{} -Evidence $script:evidence -RequiredBranch 'develop').allowed | Should Be $false
        [IO.File]::WriteAllText($script:planFile, 'tampered fixture')
        (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $script:plan -Approval $script:approval -Evidence $script:evidence -RequiredBranch 'develop').allowed | Should Be $false
    }
    It 'rejects coerced booleans and incomplete matching metadata' {
        $evidence=$script:evidence.Clone(); $evidence.authenticated='false'
        (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $script:plan -Approval $script:approval -Evidence $evidence -RequiredBranch 'develop').allowed | Should Be $false
        $plan=$script:plan.Clone();$approval=$script:approval.Clone();$plan.stack='';$approval.stack=''
        (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $plan -Approval $approval -Evidence $script:evidence -RequiredBranch 'develop').allowed | Should Be $false
    }
    It 'rejects a tampered readable rendering' {
        [IO.File]::WriteAllText($script:renderingFile, 'altered rendering')
        (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $script:plan -Approval $script:approval -Evidence $script:evidence -RequiredBranch 'develop').allowed | Should Be $false
    }
    It 'requires authenticated approval, a reviewer and the same protected artifact location' {
        foreach($change in @(@{authenticated=$false},@{reviewer=''},@{artifactLocation='other'})) {
            $approval=$script:approval.Clone();foreach($key in $change.Keys){$approval[$key]=$change[$key]}
            (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $script:plan -Approval $approval -Evidence $script:evidence -RequiredBranch 'develop').allowed | Should Be $false
        }
        $evidence=$script:evidence.Clone();$evidence.artifactLocation='other'
        (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $script:plan -Approval $script:approval -Evidence $evidence -RequiredBranch 'develop').allowed | Should Be $false
    }
    It 'rejects recreation previews even if every supplied record describes the preview' {
        $script:plan.artifactKind='preview';$script:approval.artifactKind='preview';$script:evidence.artifactKind='preview'
        (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $script:plan -Approval $script:approval -Evidence $script:evidence -RequiredBranch 'develop').allowed | Should Be $false
    }
    It 'rejects malformed matching identity and digest fields' {
        foreach($field in @('inputDigest','baselineDigest','commit','tree','runId','prId')) {
            $plan=$script:plan.Clone();$approval=$script:approval.Clone();$evidence=$script:evidence.Clone()
            $plan[$field]='invalid';$approval[$field]='invalid'
            switch($field) { 'commit' {$evidence.prCommit='invalid'} 'tree' {$evidence.promotedTree='invalid'} default {$evidence[$field]='invalid'} }
            (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $plan -Approval $approval -Evidence $evidence -RequiredBranch 'develop').allowed | Should Be $false
        }
    }
    It 'binds an export scope digest when present' {
        $script:plan.scopeDigest=('d'*64);$script:approval.scopeDigest=('d'*64);$script:evidence.scopeDigest=('d'*64)
        (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $script:plan -Approval $script:approval -Evidence $script:evidence -RequiredBranch 'develop').allowed | Should Be $true
        $script:evidence.scopeDigest=('e'*64)
        (Test-ApprovedPlan -PlanPath $script:planFile -RenderingPath $script:renderingFile -PlanMetadata $script:plan -Approval $script:approval -Evidence $script:evidence -RequiredBranch 'develop').allowed | Should Be $false
    }
}
