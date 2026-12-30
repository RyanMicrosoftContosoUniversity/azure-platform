. (Join-Path $PSScriptRoot '..\..\scripts\ci\invoke-dashboard-pilot-plan.ps1')
. (Join-Path $PSScriptRoot 'fixtures\legacy-dashboard.ps1')

Describe 'Dashboard pilot plan orchestration' {
    BeforeEach {
        $case=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'));[void](New-Item -ItemType Directory -Path $case)
        $script:root=Join-Path $case 'root';$script:private=Join-Path $case 'private'
        [void](New-Item -ItemType Directory -Path $script:root);[void](New-Item -ItemType Directory -Path $script:private)
        New-LegacyDashboardFixture -Destination $script:root
        $script:template=Join-Path $script:private 'input.json';[IO.File]::WriteAllText($script:template,'{"synthetic":true}')
        $script:sub='00000000-0000-0000-0000-000000000001';$script:group="/subscriptions/$script:sub/resourceGroups/dashboards"
        $script:dashboard="$script:group/providers/Microsoft.Portal/dashboards/7618d74a-144e-4c58-a008-468223e78176"
        $script:resources=@(@{id=$script:group;apiVersion='2025-04-01';digest=('e'*64)},@{id=$script:dashboard;apiVersion='2022-12-01-preview';digest=('f'*64)})
        $script:parameters=@{Root=$script:root;PrivateRoot=$script:private;Subscription=$script:sub;StateKey='pilot/dashboard.tfstate';Assignments=@();InputPath=$script:template;InputIdentity='dashboard-input-v1';InputDigest=(Get-FileHash $script:template -Algorithm SHA256).Hash.ToLowerInvariant();Resources=$script:resources;ScopeComplete=$true;RunId='42';PrId='5';Commit=('a'*40);Tree=('b'*40);Environment='production';ArtifactLocation='protected/run-42';PlanContext='linux-pinned-v1'}
        $script:plan=@{resource_changes=@(@{address='azapi_resource.resource_group';mode='managed';change=@{actions=@('no-op');importing=@{id=$script:group};after=@{id=$script:group};after_unknown=@{}}},@{address='azapi_resource.dashboard';mode='managed';change=@{actions=@('no-op');importing=@{id=$script:dashboard};after=@{id=$script:dashboard};after_unknown=@{}}})}
        Mock Invoke-DashboardProviderInspection {[pscustomobject]@{allowed=$true}}
        Mock Get-BackendKeyListing {[pscustomobject]@{complete=$true;keys=@()}}
        Mock Get-PlanFreshnessObservation {[pscustomobject]@{complete=$true;stateKey='pilot/dashboard.tfstate';stateExists=$false;stateLineage=$null;stateSerial=$null;stateDigest=$null;resources=$script:resources}}
        Mock Invoke-TerraformSavedPlan {[IO.File]::WriteAllText($PlanPath,'plan');[IO.File]::WriteAllText($RenderingPath,'rendering')}
        Mock Read-TerraformPlan {$script:plan}
        function global:az {$global:LASTEXITCODE=0;$script:sub}
    }
    AfterEach {Remove-Item Function:\az -ErrorAction SilentlyContinue}
    It 'creates a protected metadata record for the exact import-only plan without inventing approval' {
        $result=Invoke-DashboardPilotPlan @script:parameters
        $metadata=Get-Content -Raw -LiteralPath $result.metadataPath | ConvertFrom-Json
        $metadata.status | Should Be 'generated';$metadata.approval | Should BeNullOrEmpty
        $metadata.inputDigest | Should Be $script:parameters.InputDigest
        $metadata.baselineDigest | Should Be ((Get-FileHash $result.baselinePath -Algorithm SHA256).Hash.ToLowerInvariant())
        Assert-MockCalled Invoke-DashboardProviderInspection -Times 1 -Exactly -Scope It
        Assert-MockCalled Invoke-TerraformSavedPlan -Times 1 -Exactly -Scope It
    }
    It 'blocks missing scope, changed inputs and unapproved resource changes' {
        $script:parameters.ScopeComplete=$false
        $failed=$false;try {Invoke-DashboardPilotPlan @script:parameters} catch {$failed=$true};$failed | Should Be $true
        $script:parameters.ScopeComplete=$true;$script:parameters.InputDigest=('0'*64)
        $failed=$false;try {Invoke-DashboardPilotPlan @script:parameters} catch {$failed=$true};$failed | Should Be $true
        $script:parameters.InputDigest=(Get-FileHash $script:template -Algorithm SHA256).Hash.ToLowerInvariant()
        $script:plan.resource_changes[0].change.actions=@('update')
        $failed=$false;try {Invoke-DashboardPilotPlan @script:parameters} catch {$failed=$true};$failed | Should Be $true
        @(Get-ChildItem -LiteralPath $script:private -Filter 'pilot-plan-*').Count | Should Be 0
    }
    It 'does not plan against a key that became occupied after listing' {
        Mock Get-PlanFreshnessObservation {[pscustomobject]@{complete=$true;stateKey='pilot/dashboard.tfstate';stateExists=$true;stateLineage='11111111-1111-1111-1111-111111111111';stateSerial=1;stateDigest=('d'*64);resources=$script:resources}}
        $failed=$false;try {Invoke-DashboardPilotPlan @script:parameters} catch {$failed=$true}
        $failed | Should Be $true
        Assert-MockCalled Invoke-TerraformSavedPlan -Times 0 -Exactly -Scope It
        @(Get-ChildItem -LiteralPath $script:private -Filter 'pilot-plan-*').Count | Should Be 0
    }
    It 'blocks a different authenticated subscription or incomplete pilot scope' {
        $script:parameters.Resources=@($script:resources[0])
        $failed=$false;try {Invoke-DashboardPilotPlan @script:parameters} catch {$failed=$true}
        $failed | Should Be $true
        $script:parameters.Resources=$script:resources
        function global:az {$global:LASTEXITCODE=0;'00000000-0000-0000-0000-000000000002'}
        $failed=$false;try {Invoke-DashboardPilotPlan @script:parameters} catch {$failed=$true}
        $failed | Should Be $true
        Assert-MockCalled Invoke-TerraformSavedPlan -Times 0 -Exactly -Scope It
    }
    It 'plans the export-derived AzureRM imports with the bound private input' {
        $source=Join-Path $PSScriptRoot '..\..\stacks\resource-groups\dashboards'
        Get-ChildItem -LiteralPath $script:root -Force | Remove-Item -Force
        $hashes=@{}
        foreach($file in @('main.tf','variables.tf','versions.tf','imports.tf','.terraform.lock.hcl','dashboard-properties.json')){
            Copy-Item -LiteralPath (Join-Path $source $file) -Destination (Join-Path $script:root $file)
            $hashes[$file]=(Get-FileHash (Join-Path $script:root $file) -Algorithm SHA256).Hash.ToLowerInvariant()
        }
        $factory="/subscriptions/$script:sub/resourceGroups/external/providers/Microsoft.DataFactory/factories/example"
        [IO.File]::WriteAllText($script:template,(@{subscription_id=$script:sub;data_factory_resource_id=$factory}|ConvertTo-Json -Compress))
        $script:parameters.InputDigest=(Get-FileHash $script:template -Algorithm SHA256).Hash.ToLowerInvariant()
        $script:parameters.ExportSourceHashes=$hashes
        $script:parameters.ScopeDigest=('d'*64)
        $script:plan.resource_changes[0].address='azurerm_resource_group.resource_group'
        $script:plan.resource_changes[1].address='azurerm_portal_dashboard.dashboard'
        $result=Invoke-DashboardPilotPlan @script:parameters
        $vars=Get-Content -Raw (Join-Path (Split-Path $result.planPath) 'inputs.tfvars.json') | ConvertFrom-Json
        $vars.data_factory_resource_id | Should Be $factory
        (Get-Content -Raw $result.metadataPath | ConvertFrom-Json).inputDigest | Should Be $script:parameters.InputDigest
        (Get-Content -Raw $result.metadataPath | ConvertFrom-Json).scopeDigest | Should Be $script:parameters.ScopeDigest
        [IO.File]::WriteAllText($script:template,(@{subscription_id='00000000-0000-0000-0000-000000000002';data_factory_resource_id=$factory}|ConvertTo-Json -Compress))
        $script:parameters.InputDigest=(Get-FileHash $script:template -Algorithm SHA256).Hash.ToLowerInvariant()
        $failed=$false;try {Invoke-DashboardPilotPlan @script:parameters} catch {$failed=$true};$failed | Should Be $true
        [IO.File]::WriteAllText($script:template,(@{subscription_id=$script:sub;data_factory_resource_id=$factory}|ConvertTo-Json -Compress))
        $script:parameters.InputDigest=(Get-FileHash $script:template -Algorithm SHA256).Hash.ToLowerInvariant()
        $script:plan.resource_changes[1].change.actions=@('update')
        $failed=$false;try {Invoke-DashboardPilotPlan @script:parameters} catch {$failed=$true};$failed | Should Be $true
        $script:plan.resource_changes[1].change.actions=@('no-op')
        [IO.File]::AppendAllText((Join-Path $script:root 'dashboard-properties.json'),' ')
        $failed=$false;try {Invoke-DashboardPilotPlan @script:parameters} catch {$failed=$true};$failed | Should Be $true
    }
}
