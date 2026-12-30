function Test-ImportOnlyPlan {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Plan, [Parameter(Mandatory)][object[]]$ExpectedImports)
    $denied = [pscustomobject]@{ allowed = $false }
    if ($null -eq $Plan.resource_changes -or -not $ExpectedImports.Count -or @($Plan.resource_drift | Where-Object { $null -ne $_ }).Count) { return $denied }
    $expected = [System.Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
    $ids = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in $ExpectedImports) {
        $address=[string]$entry.address; $id=([string]$entry.id).TrimEnd('/')
        if (-not $address -or $id -notmatch '(?i)^/subscriptions/[^/]+/[^?#]+$' -or $expected.ContainsKey($address) -or -not $ids.Add($id)) { return $denied }
        $expected.Add($address,$id)
    }
    function Contains-Unknown($value) {
        if ($null -eq $value) { return $false }
        if ($value -is [bool]) { return $value }
        if ($value -is [System.Collections.IDictionary]) { foreach ($child in $value.Values) { if (Contains-Unknown $child) { return $true } }; return $false }
        if ($value -is [System.Collections.IEnumerable] -and $value -isnot [string]) { foreach ($child in $value) { if (Contains-Unknown $child) { return $true } }; return $false }
        if ($value -is [pscustomobject]) { foreach ($p in $value.PSObject.Properties) { if (Contains-Unknown $p.Value) { return $true } }; return $false }
        return $true
    }
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($resource in $Plan.resource_changes) {
        if (-not $resource.address -or -not $seen.Add([string]$resource.address) -or -not $resource.mode -or -not $resource.change -or $resource.change.actions -isnot [array]) { return $denied }
        $action = @($resource.change.actions) -join ','
        if ($resource.mode -eq 'data' -and $action -in @('no-op','read') -and -not $resource.change.importing) { continue }
        if ($resource.mode -ne 'managed' -or $action -ne 'no-op' -or $null -eq $resource.change.after_unknown -or (Contains-Unknown $resource.change.after_unknown)) { return $denied }
        if ($resource.change.importing) {
            $address=[string]$resource.address; $importId=([string]$resource.change.importing.id).TrimEnd('/')
            if (-not $expected.ContainsKey($address) -or $expected[$address] -ine $importId -or $resource.change.importing.unknown) { return $denied }
            [void]$expected.Remove($address)
        }
    }
    [pscustomobject]@{ allowed = ($expected.Count -eq 0) }
}
