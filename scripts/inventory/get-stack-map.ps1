function Get-FoundationStackMap {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Records,
        [object[]]$ExistingAssignments = @(),
        [object[]]$StackKeys = @()
    )

    $issues = [System.Collections.Generic.List[object]]::new()
    $assignments = @{}
    $holds = @{}
    foreach ($assignment in $ExistingAssignments) {
        $id = [string]$assignment.id
        if (-not $id -or -not $assignment.stack) {
            $issues.Add([pscustomobject]@{ code = 'invalid-assignment' })
            continue
        }
        $key = $id.TrimEnd('/').ToLowerInvariant()
        if (-not $assignments.ContainsKey($key)) { $assignments[$key] = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase) }
        [void]$assignments[$key].Add([string]$assignment.stack)
        if ($assignment.classification -eq 'unresolved') { $holds[$key] = if ($assignment.reason) { [string]$assignment.reason } else { 'Ownership remains unresolved.' } }
    }
    foreach ($key in $assignments.Keys) {
        if ($assignments[$key].Count -gt 1) { $issues.Add([pscustomobject]@{ code = 'duplicate-ownership'; id = $key }) }
    }
    $keys = @{}
    $stackKey = @{}
    foreach ($entry in $StackKeys) {
        if (-not $entry.stack -or -not $entry.key) { $issues.Add([pscustomobject]@{ code = 'invalid-key' }); continue }
        $key = ([string]$entry.key).ToLowerInvariant()
        $name = ([string]$entry.stack).ToLowerInvariant()
        if ($keys.ContainsKey($key) -and $keys[$key] -ne $entry.stack) { $issues.Add([pscustomobject]@{ code = 'duplicate-key'; key = $entry.key }) }
        else { $keys[$key] = [string]$entry.stack }
        if ($stackKey.ContainsKey($name) -and $stackKey[$name] -ne $key) { $issues.Add([pscustomobject]@{ code = 'multiple-stack-keys'; stack = $entry.stack }) }
        else { $stackKey[$name] = $key }
    }

    $mapped = [System.Collections.Generic.List[object]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($record in $Records) {
        $id = if ($record.id) { [string]$record.id } else { [string]$record.ResourceId }
        $type = [string]$record.type
        $group = [string]$record.resourceGroup
        if (-not $group -and $record.scope -match '(?i)/resourceGroups/([^/]+)') { $group = $Matches[1] }
        if (-not $group -and $id -match '(?i)/resourceGroups/([^/]+)') { $group = $Matches[1] }
        $id = $id.TrimEnd('/')
        if (-not $id -or -not $seen.Add($id)) { $issues.Add([pscustomobject]@{ code = 'duplicate-or-missing-record'; id = $id }); continue }
        $normalized = $id.ToLowerInvariant()
        $stack = $null
        $classification = 'proposed'
        $reason = 'Candidate only; owner, lifecycle, dependencies and state membership require review.'
        if ($normalized -match '^/subscriptions/[^/]+/resourcegroups/terraform-foundation-rg(?:/|$)' -or $normalized -match '^/subscriptions/[^/]+/resourcegroups/terraform-rg$' -or $normalized -match '^/subscriptions/[^/]+/resourcegroups/terraform-rg/providers/microsoft\.storage/storageaccounts/terraformsaeheus2(?:/|$)') {
            $classification = 'external'
            $reason = 'Existing state backend or its containing resource group is protected.'
        } elseif ($assignments.ContainsKey($normalized) -and $assignments[$normalized].Count -gt 1) {
            $classification = 'unresolved'
            $reason = 'Conflicting proposed owners require review.'
        } elseif ($assignments.ContainsKey($normalized)) {
            $stack = @($assignments[$normalized])[0]
        } elseif ($type -ieq 'Microsoft.OperationalInsights/workspaces') {
            $stack = 'shared-observability'
        } elseif ($type -ieq 'Microsoft.Authorization/roleAssignments') {
            $stack = 'governance'
        } elseif ($group) {
            $stack = 'resource-group/' + $group.ToLowerInvariant()
        } else {
            $classification = 'unresolved'
            $reason = 'Subscription-scoped record has no verified proposal.'
        }
        if ($holds.ContainsKey($normalized) -and $classification -ne 'external') { $classification = 'unresolved'; $reason = $holds[$normalized] }
        if ($record.classification -eq 'unresolved' -and $classification -ne 'external') {
            $classification = 'unresolved'
            $reason = if ($record.reason) { [string]$record.reason } else { 'Record requires reconciliation.' }
        }
        if ($type -ieq 'Microsoft.OperationalInsights/workspaces' -and $stack -and $stack -ne 'shared-observability') {
            $issues.Add([pscustomobject]@{ code = 'workspace-assignment-exception'; id = $id })
        }
        $mapped.Add([pscustomobject]@{ id = $id; type = $type; resourceGroup = $group; stack = $stack; classification = $classification; reason = $reason })
    }
    foreach ($group in @($mapped | Where-Object resourceGroup | Group-Object { $_.resourceGroup.ToLowerInvariant() })) {
        $shared = @($group.Group | Where-Object { $_.stack -in @('governance', 'shared-networking', 'shared-observability') })
        $workload = @($group.Group | Where-Object { $_.stack -like 'resource-group/*' -or $_.stack -like 'resource-groups/*' })
        if ($shared.Count -and $workload.Count) { $issues.Add([pscustomobject]@{ code = 'mixed-ownership-group'; group = $group.Name }) }
    }
    [pscustomobject]@{ records = @($mapped.ToArray()); issues = @($issues.ToArray()); eligibleForAdoption = $false }
}
