$path = Join-Path $PSScriptRoot '..\..\scripts\ci\test-pilot-import-plan.ps1'
if (Test-Path $path) { . $path }

Describe 'Dashboard pilot import-only plan' {
    BeforeEach {
        $script:group='/subscriptions/s/resourceGroups/dashboard-rg'
        $script:dashboard="$($script:group)/providers/Microsoft.Portal/dashboards/dashboard"
        $script:expected=@(@{address='azurerm_resource_group.resource_group';id=$script:group},@{address='azurerm_portal_dashboard.dashboard';id=$script:dashboard})
        $script:changes=@(
            @{address='azurerm_resource_group.resource_group';mode='managed';change=@{actions=@('no-op');importing=@{id=$script:group};after_unknown=@{}}},
            @{address='azurerm_portal_dashboard.dashboard';mode='managed';change=@{actions=@('no-op');importing=@{id=$script:dashboard};after_unknown=@{}}}
        )
    }
    It 'accepts exactly the two reviewed imports with no resource changes' {
        (Test-PilotImportPlan -Plan @{resource_changes=$script:changes} -ExpectedImports $script:expected).allowed | Should Be $true
    }
    It 'rejects missing, extra, duplicate or wrong imports' {
        (Test-PilotImportPlan -Plan @{resource_changes=@($script:changes[0])} -ExpectedImports $script:expected).allowed | Should Be $false
        (Test-PilotImportPlan -Plan @{resource_changes=@($script:changes[0],$script:changes[1],$script:changes[1])} -ExpectedImports $script:expected).allowed | Should Be $false
        $extra=@{address='azurerm_portal_dashboard.extra';mode='managed';change=@{actions=@('no-op');importing=@{id="$($script:group)/providers/Microsoft.Portal/dashboards/extra"};after_unknown=@{}}}
        (Test-PilotImportPlan -Plan @{resource_changes=@($script:changes[0],$script:changes[1],$extra)} -ExpectedImports $script:expected).allowed | Should Be $false
        $extraNoop=@{address='azurerm_portal_dashboard.extra';mode='managed';change=@{actions=@('no-op');after_unknown=@{}}}
        (Test-PilotImportPlan -Plan @{resource_changes=@($script:changes[0],$script:changes[1],$extraNoop)} -ExpectedImports $script:expected).allowed | Should Be $false
        $wrong=$script:changes[1].Clone();$wrong.change=$script:changes[1].change.Clone();$wrong.change.importing=@{id="$($script:group)/providers/Microsoft.Portal/dashboards/other"}
        (Test-PilotImportPlan -Plan @{resource_changes=@($script:changes[0],$wrong)} -ExpectedImports $script:expected).allowed | Should Be $false
    }
    It 'rejects updates, replacements, creates, deletes, unknown values and unreadable content' {
        foreach($actions in @(@('update'),@('create'),@('delete'),@('delete','create'),@('create','delete'))) {
            $changed=$script:changes[1].Clone();$changed.change=$script:changes[1].change.Clone();$changed.change.actions=$actions
            (Test-PilotImportPlan -Plan @{resource_changes=@($script:changes[0],$changed)} -ExpectedImports $script:expected).allowed | Should Be $false
        }
        $unknown=$script:changes[1].Clone();$unknown.change=$script:changes[1].change.Clone();$unknown.change.after_unknown=@{body=$true}
        (Test-PilotImportPlan -Plan @{resource_changes=@($script:changes[0],$unknown)} -ExpectedImports $script:expected).allowed | Should Be $false
        (Test-PilotImportPlan -Plan @{} -ExpectedImports $script:expected).allowed | Should Be $false
        $unrelated=@{address='azurerm_portal_dashboard.extra';mode='managed';change=@{actions=@('create');after_unknown=@{}}}
        (Test-PilotImportPlan -Plan @{resource_changes=@($script:changes[0],$script:changes[1],$unrelated)} -ExpectedImports $script:expected).allowed | Should Be $false
    }
    It 'rejects unexpected drift and ambiguous or duplicate expected identities' {
        (Test-PilotImportPlan -Plan @{resource_changes=$script:changes;resource_drift=@(@{address='foreign'})} -ExpectedImports $script:expected).allowed | Should Be $false
        (Test-PilotImportPlan -Plan @{resource_changes=$script:changes} -ExpectedImports @($script:expected[0],$script:expected[0])).allowed | Should Be $false
        $unknown=$script:changes[1].Clone();$unknown.change=$script:changes[1].change.Clone();$unknown.change.importing=@{id=$script:dashboard;unknown=$true}
        (Test-PilotImportPlan -Plan @{resource_changes=@($script:changes[0],$unknown)} -ExpectedImports $script:expected).allowed | Should Be $false
    }
}
