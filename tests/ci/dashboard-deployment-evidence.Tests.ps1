. (Join-Path $PSScriptRoot '..\..\scripts\ci\get-dashboard-deployment-evidence.ps1')

Describe 'Dashboard deployment evidence' {
    BeforeEach {
        $script:path=Join-Path $TestDrive 'metadata.json'
        $script:metadata=[ordered]@{runId='42';prId='5';commit=('a'*40);tree=('b'*40);stack='dashboards';state='resource-groups/dashboards.tfstate';environment='production';scopeDigest=('c'*64)}
        [IO.File]::WriteAllText($script:path,($script:metadata | ConvertTo-Json -Compress))
        $script:parameters=@{MetadataPath=$script:path;RunId=42;ExpectedPipelineId=39;PullRequestNumber=5;Commit=('a'*40);RequiredBranch='develop';Environment='production';TrustedReviewers=@('reviewer');Repository='owner/repo';GitHubToken='github-fixture';AzureDevOpsToken='ado-fixture'}
        Mock Get-AuthenticatedPlanReviewAuthorization {
            [pscustomobject]@{allowed=$true;metadataDigest=(Get-FileHash $script:path -Algorithm SHA256).Hash.ToLowerInvariant();approval=[pscustomobject]@{authenticated=$true;approved=$true;revoked=$false}}
        }
        Mock Get-MergedRevisionEvidence {
            [pscustomobject]@{authenticated=$true;merged=$true;prId='5';prCommit=('a'*40);targetBranch='develop';promotedTree=('b'*40)}
        }
    }
    It 'combines authenticated plan approval and exact merged-tree evidence' {
        $result=Get-DashboardDeploymentEvidence @script:parameters
        $result.verified | Should Be $true
        $result.merge.promotedTree | Should Be ('b'*40)
        $result.PSObject.Properties.Name -contains 'fresh' | Should Be $false
    }
    It 'rejects missing review, wrong merge and metadata substitution' {
        Mock Get-AuthenticatedPlanReviewAuthorization {[pscustomobject]@{allowed=$false}}
        (Get-DashboardDeploymentEvidence @script:parameters).verified | Should Be $false
        Mock Get-AuthenticatedPlanReviewAuthorization {
            [pscustomobject]@{allowed=$true;metadataDigest=(Get-FileHash $script:path -Algorithm SHA256).Hash.ToLowerInvariant();approval=[pscustomobject]@{authenticated=$true;approved=$true;revoked=$false}}
        }
        Mock Get-MergedRevisionEvidence {[pscustomobject]@{authenticated=$true;merged=$true;prId='5';prCommit=('a'*40);targetBranch='develop';promotedTree=('d'*40)}}
        (Get-DashboardDeploymentEvidence @script:parameters).verified | Should Be $false
        Mock Get-MergedRevisionEvidence {
            [IO.File]::AppendAllText($script:path,' ')
            [pscustomobject]@{authenticated=$true;merged=$true;prId='5';prCommit=('a'*40);targetBranch='develop';promotedTree=('b'*40)}
        }
        (Get-DashboardDeploymentEvidence @script:parameters).verified | Should Be $false
    }
    It 'rejects a wrong target or coerced authentication evidence' {
        $script:parameters.Environment='test'
        (Get-DashboardDeploymentEvidence @script:parameters).verified | Should Be $false
        $script:parameters.Environment='production'
        Mock Get-AuthenticatedPlanReviewAuthorization {[pscustomobject]@{allowed='true';metadataDigest=('a'*64);approval=@{}}}
        (Get-DashboardDeploymentEvidence @script:parameters).verified | Should Be $false
    }
    It 'keeps draft deployment behind revision review and an unconditional stop' {
        $yaml=Get-Content -Raw (Join-Path $PSScriptRoot '..\..\pipelines\terraform-deploy.yml')
        $yaml | Should Match 'dependsOn: VerifyRevision'
        $yaml | Should Match 'buildVersionToDownload: specific'
        $yaml | Should Match 'pipelineId:.*parameters\.planRunId'
        $yaml | Should Match 'Get-DashboardDeploymentEvidence'
        $yaml | Should Match "throw 'Deployment remains disabled"
        $yaml | Should Not Match 'AzureCLI@2|terraform\s+apply'
    }
}
