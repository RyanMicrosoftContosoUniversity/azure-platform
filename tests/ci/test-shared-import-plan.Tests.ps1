$path = Join-Path $PSScriptRoot '..\..\scripts\ci\test-shared-import-plan.ps1'
if (Test-Path $path) { . $path }

Describe 'Shared import-only plan' {
    BeforeEach {
        $script:id = '/subscriptions/s/resourceGroups/rg/providers/Example/shared/a'
        $script:change = @{ address='azapi_resource.shared'; mode='managed'; change=@{ actions=@('no-op'); importing=@{id=$script:id}; after_unknown=@{} } }
    }
    It 'accepts the exact reviewed import without resource changes' {
        (Test-SharedImportPlan -Plan @{ resource_changes=@($script:change) } -ExpectedAddress 'azapi_resource.shared' -ExpectedId $script:id).allowed | Should Be $true
    }
    It 'rejects missing, extra, changed or uncertain import actions' {
        $bad=$script:change.Clone(); $bad.change=@{actions=@('update');importing=@{id=$script:id};after_unknown=@{}}
        $uncertain=$script:change.Clone(); $uncertain.change=@{actions=@('no-op');importing=@{id=$script:id};after_unknown=@{name=$true}}
        foreach($plan in @(@{resource_changes=@()}, @{resource_changes=@($script:change,$script:change)}, @{resource_changes=@($bad)}, @{resource_changes=@($uncertain)}, @{})) {
            (Test-SharedImportPlan -Plan $plan -ExpectedAddress 'azapi_resource.shared' -ExpectedId $script:id).allowed | Should Be $false
        }
    }
    It 'rejects every create, delete and replacement as well as an unexpected import identity' {
        foreach($actions in @(@('create'),@('delete'),@('delete','create'))) {
            $change=$script:change.Clone(); $change.change=@{actions=$actions;importing=@{id=$script:id};after_unknown=@{}}
            (Test-SharedImportPlan -Plan @{resource_changes=@($change)} -ExpectedAddress 'azapi_resource.shared' -ExpectedId $script:id).allowed | Should Be $false
        }
        (Test-SharedImportPlan -Plan @{resource_changes=@($script:change)} -ExpectedAddress 'azapi_resource.shared' -ExpectedId '/subscriptions/s/resourceGroups/other').allowed | Should Be $false
    }
}
