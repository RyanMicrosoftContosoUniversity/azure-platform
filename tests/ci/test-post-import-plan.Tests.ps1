. (Join-Path $PSScriptRoot '..\..\scripts\ci\test-post-import-plan.ps1')

Describe 'Post-import no-change plan' {
    BeforeEach {
        $script:plan=@{format_version='1.2';terraform_version='1.13.4';complete=$true;errored=$false;applyable=$false;resource_changes=@(@{address='azapi_resource.pilot';mode='managed';change=@{actions=@('no-op')}});output_changes=@{}}
    }
    It 'accepts a complete no-change plan containing the imported resource' {
        (Test-PostImportPlan -Plan $script:plan -ExpectedAddresses @('azapi_resource.pilot')).allowed | Should Be $true
    }
    It 'rejects missing resources, pending imports and resource or output changes' {
        (Test-PostImportPlan -Plan $script:plan -ExpectedAddresses @('azapi_resource.other')).allowed | Should Be $false
        $script:plan.resource_changes[0].change.importing=@{id='some-id'}
        (Test-PostImportPlan -Plan $script:plan -ExpectedAddresses @('azapi_resource.pilot')).allowed | Should Be $false
        $script:plan.resource_changes[0].change.Remove('importing')
        $script:plan.resource_changes[0].change.actions=@('update')
        (Test-PostImportPlan -Plan $script:plan -ExpectedAddresses @('azapi_resource.pilot')).allowed | Should Be $false
        $script:plan.resource_changes[0].change.actions=@('no-op'); $script:plan.output_changes=@{value=@{actions=@('update')}}
        (Test-PostImportPlan -Plan $script:plan -ExpectedAddresses @('azapi_resource.pilot')).allowed | Should Be $false
        $script:plan.output_changes=$false
        (Test-PostImportPlan -Plan $script:plan -ExpectedAddresses @('azapi_resource.pilot')).allowed | Should Be $false
    }
    It 'rejects incomplete or errored plans, drift, malformed flags and duplicate addresses' {
        foreach($change in @(@{complete=$false},@{errored=$true},@{applyable=$true},@{complete='true'},@{terraform_version='1.12.0'},@{resource_drift=@(@{address='x'})})) {
            $p=$script:plan.Clone();foreach($key in $change.Keys){$p[$key]=$change[$key]}
            (Test-PostImportPlan -Plan $p -ExpectedAddresses @('azapi_resource.pilot')).allowed | Should Be $false
        }
        (Test-PostImportPlan -Plan $script:plan -ExpectedAddresses @('azapi_resource.pilot','azapi_resource.pilot')).allowed | Should Be $false
    }
}
