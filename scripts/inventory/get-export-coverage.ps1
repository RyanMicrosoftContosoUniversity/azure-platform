function Get-FoundationExportCoverage {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Mappings,
        [Parameter(Mandatory)][AllowEmptyString()][string]$Hcl,
        [AllowEmptyCollection()][string[]]$SkippedIds = @()
    )

    $issues = [System.Collections.Generic.List[object]]::new()
    $mapped = [System.Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
    $ids = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($item in $Mappings) {
        $id = [string]$item.id
        $type = [string]$item.resource_type
        $name = [string]$item.resource_name
        if (-not $id -or -not $ids.Add($id) -or $type -notmatch '^[a-zA-Z0-9_-]+$' -or $name -notmatch '^[a-zA-Z0-9_-]+$') {
            $issues.Add([pscustomobject]@{ code = 'invalid-or-duplicate-mapping' })
            continue
        }
        $address = "$type.$name"
        if ($mapped.ContainsKey($address)) { $issues.Add([pscustomobject]@{ code = 'duplicate-mapped-address'; address = $address }); continue }
        $mapped[$address] = $id
    }

    # This is a conservative check of exporter-produced blocks, not an HCL parser.
    if ($Hcl -match '(?m)<<-?[A-Za-z_][A-Za-z0-9_]*') { $issues.Add([pscustomobject]@{ code = 'heredoc-requires-manual-review' }) }
    if ($Hcl -match '/\*') { $issues.Add([pscustomobject]@{ code = 'block-comment-requires-manual-review' }) }
    $generated = [System.Collections.Generic.Dictionary[string,bool]]::new([StringComparer]::Ordinal)
    $blocks = [regex]::Matches($Hcl, '(?m)^resource\s+"([a-zA-Z0-9_-]+)"\s+"([a-zA-Z0-9_-]+)"\s*\{')
    if ([regex]::Matches($Hcl, '(?m)^\s*resource\b').Count -ne $blocks.Count) { $issues.Add([pscustomobject]@{ code = 'unrecognized-resource-block' }) }
    foreach ($block in $blocks) {
        $address = "$($block.Groups[1].Value).$($block.Groups[2].Value)"
        if ($generated.ContainsKey($address)) { $issues.Add([pscustomobject]@{ code = 'duplicate-generated-address'; address = $address }) }
        else { $generated[$address] = $true }
    }
    $missing = @($mapped.Keys | Where-Object { -not $generated.ContainsKey($_) } | Sort-Object)
    $unmapped = @($generated.Keys | Where-Object { -not $mapped.ContainsKey($_) } | Sort-Object)
    foreach ($address in $unmapped) { $issues.Add([pscustomobject]@{ code = 'unmapped-generated-address'; address = $address }) }
    $skipped = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($id in $SkippedIds) {
        if (-not $id -or -not $skipped.Add($id)) { $issues.Add([pscustomobject]@{ code = 'invalid-or-duplicate-skipped-id' }); continue }
        if (-not $ids.Contains($id)) { $issues.Add([pscustomobject]@{ code = 'skipped-id-not-mapped'; id = $id }) }
    }
    [pscustomobject]@{
        mappedCount = $mapped.Count
        generatedCount = $generated.Count
        skippedCount = $skipped.Count
        missingAddresses = $missing
        issues = @($issues.ToArray())
        allMappedBlocksPresent = ($mapped.Count -gt 0 -and $missing.Count -eq 0 -and $unmapped.Count -eq 0 -and $skipped.Count -eq 0 -and $issues.Count -eq 0)
        eligibleForAdoption = $false
    }
}
