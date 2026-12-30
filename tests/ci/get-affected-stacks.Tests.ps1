$path = Join-Path $PSScriptRoot '..\..\scripts\ci\get-affected-stacks.ps1'
if (Test-Path $path) { . $path }

Describe 'Affected stack discovery' {
    BeforeEach {
        $script:stacks = @(
            @{ name = 'alpha'; root = 'stacks/resource-groups/alpha'; modules = @('modules/shared') },
            @{ name = 'beta'; root = 'stacks/resource-groups/beta'; modules = @('modules/shared') },
            @{ name = 'gamma'; root = 'stacks/governance'; modules = @() }
        )
    }

    It 'finds every directly changed stack for an explicitly targeted production feature PR' {
        $result = Get-AffectedStacks -ChangedPaths @('stacks/resource-groups/alpha/main.tf', 'stacks/governance/versions.tf') -Stacks $script:stacks -TargetEnvironment 'production' -BranchType 'feature'
        @($result | Where-Object name -eq 'alpha').Count | Should Be 1
        @($result | Where-Object name -eq 'gamma').Count | Should Be 1
        @($result).Count | Should Be 2
    }

    It 'includes all declared consumers of a changed shared module' {
        $result = Get-AffectedStacks -ChangedPaths @('modules/shared/main.tf') -Stacks $script:stacks -TargetEnvironment 'production' -BranchType 'feature'
        @($result).Count | Should Be 2
        @($result | Where-Object name -eq 'beta').Count | Should Be 1
    }

    It 'fails closed for unmapped infrastructure changes and missing release targets' {
        $unmapped = $false; $missingTarget = $false
        try { Get-AffectedStacks -ChangedPaths @('modules/unknown/main.tf') -Stacks $script:stacks -TargetEnvironment 'production' -BranchType 'feature' } catch { $unmapped = $true }
        try { Get-AffectedStacks -ChangedPaths @('stacks/governance/main.tf') -Stacks $script:stacks -TargetEnvironment '' -BranchType 'release' } catch { $missingTarget = $true }
        $unmapped | Should Be $true
        $missingTarget | Should Be $true
    }
}
