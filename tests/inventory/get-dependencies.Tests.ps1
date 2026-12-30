$scriptPath = Join-Path $PSScriptRoot '..\..\scripts\inventory\get-dependencies.ps1'
if (Test-Path $scriptPath) { . $scriptPath }

Describe 'Read-only dependency discovery' {
    It 'distinguishes exact, ancestor and unresolved targets without approving lifecycle ownership' {
        $group = '/subscriptions/s/resourceGroups/rg'
        $parent = "$group/providers/Example/things/a"
        $source = "$group/providers/Example/apps/app"
        $result = Get-FoundationDependencies -Resources @(
            @{ id = $source; properties = @{ exact = $parent; child = "$parent/children/b"; missing = '/subscriptions/other/resourceGroups/unknown/providers/Example/things/c' } },
            @{ id = $parent }
        ) -StackMap @(@{ id = $source; stack = 'resource-groups/rg' }, @{ id = $parent; stack = 'shared-networking' })
        @($result.dependencies | Where-Object match -eq 'exact').Count | Should Be 1
        @($result.dependencies | Where-Object match -eq 'ancestor').Count | Should Be 1
        @($result.dependencies | Where-Object match -eq 'unresolved').Count | Should Be 1
        @($result.dependencies | Where-Object lifecycleConstraint -ne 'unverified').Count | Should Be 0
        @($result.coverage | Where-Object status -eq 'incomplete').Count | Should BeGreaterThan 0
    }
}
