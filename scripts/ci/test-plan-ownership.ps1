function Test-PlanOwnership {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Plan,
        [Parameter(Mandatory)][string]$StackName,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$OwnershipRecords,
        [switch]$OwnershipComplete
    )
    $denied = [pscustomobject]@{ allowed = $false }
    if (-not $OwnershipComplete -or -not $StackName -or $null -eq $Plan.resource_changes) { return $denied }
    foreach ($change in $Plan.resource_changes) {
        if (-not $change.address -or -not $change.mode -or $null -eq $change.change -or $null -eq $change.change.actions) { return $denied }
        $actions = @($change.change.actions)
        if (-not $actions.Count -or @($actions | Where-Object { $_ -notin @('no-op','read','create','update','delete') }).Count) { return $denied }
        if (($actions -join ',') -notin @('no-op','read','create','update','delete','delete,create','create,delete')) { return $denied }
        if ($change.mode -eq 'data' -and @($actions | Where-Object { $_ -notin @('read','no-op') }).Count -eq 0) { continue }
        if ($change.mode -ne 'managed') { return $denied }
        if ($actions.Count -eq 1 -and $actions[0] -eq 'no-op' -and -not $change.change.importing) { continue }
        if ($actions -contains 'read') { return $denied }
        $beforeId = [string]$change.change.before.id
        $afterId = [string]$change.change.after.id
        $importId = [string]$change.change.importing.id
        if ($change.change.importing -and (-not $importId -or ($afterId -and $afterId.TrimEnd('/') -ine $importId.TrimEnd('/')))) { return $denied }
        $ids = @(@($beforeId, $afterId, $importId) | Where-Object { $_ } | Select-Object -Unique)
        foreach ($id in $ids) {
            if ($id -notmatch '(?i)^/subscriptions/[^/]+/' -or $id -match '(?i)/resourcegroups/(terraform-rg|terraform-foundation-rg)(?:/|$)|/workspaces/fabric-law(?:/|$)|/providers/microsoft\.authorization/policy') { return $denied }
            $matches = @($OwnershipRecords | Where-Object { $_.id -and ([string]$_.id).TrimEnd('/') -ieq $id.TrimEnd('/') })
            if ($matches.Count -ne 1 -or $matches[0].owner -ine $StackName -or $matches[0].classification -ne 'verified' -or $matches[0].protected -isnot [bool] -or $matches[0].protected) { return $denied }
        }
        if ($actions -contains 'create' -and -not $afterId) {
            $matches = @($OwnershipRecords | Where-Object { $_.address -ceq $change.address -and $_.plannedCreate -is [bool] -and $_.plannedCreate })
            if ($matches.Count -ne 1) { return $denied }
            $record = $matches[0]; $after = $change.change.after; $unknown = $change.change.after_unknown
            if ($record.owner -ine $StackName -or $record.classification -ne 'verified' -or $record.protected -isnot [bool] -or $record.protected -or -not $after -or -not $record.approvedType -or -not $record.approvedName -or -not $record.approvedParentId -or $record.approvedParentId -match '(?i)/resourcegroups/(terraform-rg|terraform-foundation-rg)(?:/|$)') { return $denied }
            if ($unknown.type -or $unknown.name -or $unknown.parent_id -or $after.type -cne $record.approvedType -or $after.name -cne $record.approvedName -or $after.parent_id -ine $record.approvedParentId) { return $denied }
        } elseif (-not $ids.Count) { return $denied }
    }
    [pscustomobject]@{ allowed = $true }
}
