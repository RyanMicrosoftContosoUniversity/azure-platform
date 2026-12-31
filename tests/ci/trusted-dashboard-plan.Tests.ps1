. (Join-Path $PSScriptRoot '..\..\scripts\ci\invoke-trusted-dashboard-plan.ps1')

Describe 'Trusted dashboard plan orchestration' {
    BeforeEach {
        $script:scratch=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'));[void](New-Item -ItemType Directory -Path $script:scratch)
        $script:root=Join-Path $script:scratch 'root';[void](New-Item -ItemType Directory -Path $script:root)
        $source=Join-Path $PSScriptRoot '..\..\stacks\resource-groups\dashboards';$hashes=@{}
        foreach($file in @('main.tf','variables.tf','versions.tf','imports.tf','.terraform.lock.hcl','dashboard-properties.json')){
            Copy-Item -LiteralPath (Join-Path $source $file) -Destination (Join-Path $script:root $file)
            $hashes[$file]=(Get-FileHash (Join-Path $script:root $file) -Algorithm SHA256).Hash.ToLowerInvariant()
        }
        $script:sub='00000000-0000-0000-0000-000000000001';$group="/subscriptions/$script:sub/resourceGroups/dashboards"
        $factory="/subscriptions/$script:sub/resourceGroups/external/providers/Microsoft.DataFactory/factories/example"
        $script:input=Join-Path $script:scratch 'input.json';[IO.File]::WriteAllText($script:input,(@{subscription_id=$script:sub;data_factory_resource_id=$factory}|ConvertTo-Json -Compress))
        $script:manifest=Join-Path $script:scratch 'manifest.json'
        $data=@{subscriptionId=$script:sub;stateKey='resource-groups/dashboards.tfstate';environment='production';ownerReviewer='reviewer';resourceIds=@($group,"$group/providers/Microsoft.Portal/dashboards/7618d74a-144e-4c58-a008-468223e78176");externalDataFactoryId=$factory;inputIdentity='dashboard-input-v1';inputDigest=(Get-FileHash $script:input -Algorithm SHA256).Hash.ToLowerInvariant();sourceHashes=$hashes;scopeComplete=$true;ownershipReviewComplete=$true;dependenciesComplete=$true}
        [IO.File]::WriteAllText($script:manifest,($data|ConvertTo-Json -Depth 10 -Compress))
        $script:parameters=@{ReviewedRoot=$script:root;ManifestPath=$script:manifest;ManifestDigest=(Get-FileHash $script:manifest -Algorithm SHA256).Hash.ToLowerInvariant();Reviewer='reviewer';PrivateInputPath=$script:input;ScratchRoot=$script:scratch;SubscriptionId=$script:sub;RunId='42';PrId='5';Commit=('a'*40);Tree=('b'*40);Environment='production';PipelineId=39}
        Mock Get-FoundationBackendContainers {[pscustomobject]@{complete=$true;names=@('tf-state-container')}}
        Mock Test-FoundationStateOwnership {[pscustomobject]@{eligible=$true;issues=@()}}
        Mock Invoke-DashboardPilotPlan {
            $dir=Join-Path $script:scratch 'mock-plan';[void](New-Item -ItemType Directory -Path $dir)
            $plan=Join-Path $dir 'plan.tfplan';$render=Join-Path $dir 'plan.txt';$baseline=Join-Path $dir 'baseline.json';$metadata=Join-Path $dir 'metadata.json'
            [IO.File]::WriteAllText($plan,'plan');[IO.File]::WriteAllText($render,'render');[IO.File]::WriteAllText($baseline,'baseline')
            [IO.File]::WriteAllText((Join-Path $dir 'inputs.tfvars.json'),'private')
            Write-PlanMetadata -PlanPath $plan -RenderingPath $render -BaselinePath $baseline -OutputPath $metadata -RunId $RunId -PrId $PrId -Commit $Commit -Tree $Tree -Stack 'dashboards' -Environment $Environment -State $StateKey -InputIdentity $InputIdentity -InputDigest $InputDigest -Context $PlanContext -ArtifactLocation $ArtifactLocation -ScopeDigest $ScopeDigest
            [pscustomobject]@{planPath=$plan;renderingPath=$render;baselinePath=$baseline;metadataPath=$metadata}
        }
    }
    It 'checks existing ownership and stages only the reviewed plan artifacts' {
        $result=Invoke-TrustedDashboardPlan @script:parameters
        $result.allowed | Should Be $true
        @((Get-ChildItem -LiteralPath $result.artifactDirectory).Name | Sort-Object) -join ',' | Should Be 'baseline.json,metadata.json,plan.tfplan,plan.txt'
        (Get-Content -Raw (Join-Path $result.artifactDirectory 'metadata.json') | ConvertFrom-Json).scopeDigest | Should Be $script:parameters.ManifestDigest
        Assert-MockCalled Test-FoundationStateOwnership -Times 1 -Exactly -Scope It
        Assert-MockCalled Invoke-DashboardPilotPlan -Times 1 -Exactly -Scope It
    }
    It 'does not initialize or plan when ownership or backend coverage is unresolved' {
        Mock Test-FoundationStateOwnership {[pscustomobject]@{eligible=$false;issues=@(@{code='unreadable-or-unsupported-state'})}}
        $blocked=Invoke-TrustedDashboardPlan @script:parameters
        $blocked.allowed | Should Be $false
        $blocked.reason | Should Be 'state-ownership-unresolved'
        Assert-MockCalled Invoke-DashboardPilotPlan -Times 0 -Exactly -Scope It
        Mock Get-FoundationBackendContainers {[pscustomobject]@{complete=$true;names=@('tf-state-container','other')}}
        $blocked=Invoke-TrustedDashboardPlan @script:parameters
        $blocked.allowed | Should Be $false
        $blocked.reason | Should Be 'backend-container-coverage-unresolved'
        Assert-MockCalled Invoke-DashboardPilotPlan -Times 0 -Exactly -Scope It
    }
    It 'rejects changed scope or private input before touching the backend' {
        [IO.File]::AppendAllText($script:manifest,' ')
        (Invoke-TrustedDashboardPlan @script:parameters).allowed | Should Be $false
        Assert-MockCalled Get-FoundationBackendContainers -Times 0 -Exactly -Scope It
    }
    It 'rejects private input that differs from the reviewed Data Factory dependency' {
        $data=Get-Content -Raw $script:manifest | ConvertFrom-Json
        $data.externalDataFactoryId="/subscriptions/$script:sub/resourceGroups/external/providers/Microsoft.DataFactory/factories/other"
        [IO.File]::WriteAllText($script:manifest,($data | ConvertTo-Json -Depth 10 -Compress))
        $script:parameters.ManifestDigest=(Get-FileHash $script:manifest -Algorithm SHA256).Hash.ToLowerInvariant()
        (Invoke-TrustedDashboardPlan @script:parameters).allowed | Should Be $false
        Assert-MockCalled Get-FoundationBackendContainers -Times 0 -Exactly -Scope It
    }
}
