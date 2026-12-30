function Test-PostImportPlan {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Plan, [Parameter(Mandatory)][string[]]$ExpectedAddresses)
    $denied=[pscustomobject]@{allowed=$false}
    if ($Plan.format_version -cne '1.2' -or $Plan.terraform_version -cne '1.13.4' -or
        $Plan.complete -isnot [bool] -or -not $Plan.complete -or
        $Plan.errored -isnot [bool] -or $Plan.errored -or
        $Plan.applyable -isnot [bool] -or $Plan.applyable -or
        $Plan.resource_changes -isnot [array] -or @($Plan.resource_drift | Where-Object { $null -ne $_ }).Count -or
        -not $ExpectedAddresses.Count) { return $denied }
    $expected=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach($address in $ExpectedAddresses) {
        if ([string]::IsNullOrWhiteSpace($address) -or -not $expected.Add($address)) { return $denied }
    }
    $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach($resource in $Plan.resource_changes) {
        if (-not $resource.address -or -not $seen.Add([string]$resource.address) -or
            $resource.mode -cnotin @('managed','data') -or $resource.change.actions -isnot [array] -or
            $resource.change.actions.Count -ne 1 -or $resource.change.actions[0] -cne 'no-op' -or $null -ne $resource.change.importing) { return $denied }
        if ($resource.mode -ceq 'managed') { [void]$expected.Remove([string]$resource.address) }
    }
    if ($null -ne $Plan.output_changes) {
        if ($Plan.output_changes -is [System.Collections.IDictionary]) { $outputs=$Plan.output_changes.Values }
        elseif ($Plan.output_changes -is [pscustomobject]) { $outputs=@($Plan.output_changes.PSObject.Properties | ForEach-Object { $_.Value }) }
        else { return $denied }
        foreach($output in $outputs) {
            if ($output.actions -isnot [array] -or $output.actions.Count -ne 1 -or $output.actions[0] -cne 'no-op') { return $denied }
        }
    }
    [pscustomobject]@{allowed=($expected.Count -eq 0)}
}
