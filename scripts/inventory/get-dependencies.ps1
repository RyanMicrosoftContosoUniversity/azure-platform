function Get-FoundationDependencies {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Resources,
        [object[]]$StackMap = @()
    )
    $byId = @{}
    $stacks = @{}
    foreach ($resource in $Resources) {
        if ($resource.id) { $byId[([string]$resource.id).TrimEnd('/').ToLowerInvariant()] = $resource }
    }
    foreach ($record in $StackMap) {
        if ($record.id) { $stacks[([string]$record.id).TrimEnd('/').ToLowerInvariant()] = $record.stack }
    }
    $found = [System.Collections.Generic.List[object]]::new()
    $truncated = $false
    function Find-Reference {
        param($Value, [string]$Path, [string]$SourceId, [int]$Depth)
        if ($Depth -gt 32) { $script:dependencyDepthExceeded = $true; return }
        if ($null -eq $Value) { return }
        if ($Value -is [string]) {
            foreach ($match in [regex]::Matches($Value, '(?i)/subscriptions/[a-z0-9-]+(?:/[a-z0-9._()~-]+)+')) {
                $target = $match.Value.TrimEnd('/')
                if ($target -ieq $SourceId) { continue }
                $candidate = $target.ToLowerInvariant()
                $kind = 'unresolved'
                $matched = $null
                if ($byId.ContainsKey($candidate)) { $kind = 'exact'; $matched = $candidate }
                else {
                    while ($candidate.LastIndexOf('/') -gt 0) {
                        $candidate = $candidate.Substring(0, $candidate.LastIndexOf('/'))
                        if ($byId.ContainsKey($candidate)) { $kind = 'ancestor'; $matched = $candidate; break }
                    }
                }
                $found.Add([pscustomobject]@{
                    consumingResource = $SourceId; consumingStack = $stacks[$SourceId.ToLowerInvariant()]
                    reference = $target; property = $Path; match = $kind; matchedResource = $matched
                    providerStack = if ($matched) { $stacks[$matched] } else { $null }
                    lifecycleConstraint = 'unverified'
                })
            }
            return
        }
        if ($Value -is [System.Collections.IDictionary]) {
            foreach ($key in $Value.Keys) { Find-Reference $Value[$key] "$Path.$key" $SourceId ($Depth + 1) }
        } elseif ($Value -is [System.Collections.IEnumerable]) {
            $index = 0
            foreach ($item in $Value) { Find-Reference $item "$Path[$index]" $SourceId ($Depth + 1); $index++ }
        } elseif ($Value -is [pscustomobject]) {
            foreach ($property in $Value.PSObject.Properties) { Find-Reference $property.Value "$Path.$($property.Name)" $SourceId ($Depth + 1) }
        }
    }
    $script:dependencyDepthExceeded = $false
    foreach ($resource in $Resources) {
        if ($resource.id) { Find-Reference $resource '$' ([string]$resource.id) 0 }
        else { $truncated = $true }
    }
    $coverage = @([pscustomobject]@{ source = 'provider-specific-and-external'; status = 'incomplete'; reason = 'Referenced IDs are clues, not a complete dependency graph; provider, data-plane, inherited and cross-subscription dependencies require review.' })
    if ($script:dependencyDepthExceeded -or $truncated) { $coverage += [pscustomobject]@{ source = 'input'; status = 'incomplete'; reason = 'One or more records lacked an ID or exceeded the recursion limit.' } }
    [pscustomobject]@{ dependencies = @($found.ToArray()); coverage = $coverage }
}
