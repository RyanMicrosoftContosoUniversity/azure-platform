. (Join-Path $PSScriptRoot 'test-import-only-plan.ps1')

function Test-PilotImportPlan {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Plan, [Parameter(Mandatory)][object[]]$ExpectedImports)
    if ($ExpectedImports.Count -ne 2) { return [pscustomobject]@{ allowed = $false } }
    $managed=@($Plan.resource_changes | Where-Object { $_.mode -eq 'managed' })
    if ($managed.Count -ne 2) { return [pscustomobject]@{ allowed = $false } }
    Test-ImportOnlyPlan -Plan $Plan -ExpectedImports $ExpectedImports
}
