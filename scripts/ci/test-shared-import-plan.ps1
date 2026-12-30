. (Join-Path $PSScriptRoot 'test-import-only-plan.ps1')

function Test-SharedImportPlan {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Plan, [Parameter(Mandatory)][string]$ExpectedAddress, [Parameter(Mandatory)][string]$ExpectedId)
    Test-ImportOnlyPlan -Plan $Plan -ExpectedImports @(@{address=$ExpectedAddress;id=$ExpectedId})
}
