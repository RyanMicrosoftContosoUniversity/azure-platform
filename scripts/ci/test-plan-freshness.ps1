function Test-PlanFreshness {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$ApprovedBaseline, [Parameter(Mandatory)]$CurrentObservation, [Parameter(Mandatory)][string]$PlanDigest, [Parameter(Mandatory)][string]$StateKey)
    $denied = [pscustomobject]@{ allowed = $false }
    if ($PlanDigest -notmatch '^[a-fA-F0-9]{64}$' -or $ApprovedBaseline.planDigest -cne $PlanDigest -or
        $StateKey -notmatch '^[A-Za-z0-9._/-]+$' -or $StateKey -match '(^/|/$|//|(^|/)\.\.?(/|$))' -or
        $ApprovedBaseline.stateKey -cne $StateKey -or $CurrentObservation.stateKey -cne $StateKey -or
        $CurrentObservation.complete -isnot [bool] -or -not $CurrentObservation.complete -or
        $ApprovedBaseline.stateExists -isnot [bool] -or $CurrentObservation.stateExists -isnot [bool] -or
        $ApprovedBaseline.stateExists -ne $CurrentObservation.stateExists -or
        $null -eq $ApprovedBaseline.resources -or $null -eq $CurrentObservation.resources) { return $denied }
    if ($ApprovedBaseline.stateExists) {
        $lineage=[guid]::Empty
        if (-not $ApprovedBaseline.stateLineage -or $ApprovedBaseline.stateLineage -cne $CurrentObservation.stateLineage -or
            -not [guid]::TryParse([string]$ApprovedBaseline.stateLineage,[ref]$lineage) -or
            $ApprovedBaseline.stateDigest -cnotmatch '^[a-f0-9]{64}$' -or $ApprovedBaseline.stateDigest -cne $CurrentObservation.stateDigest -or
            $null -eq $ApprovedBaseline.stateSerial -or $null -eq $CurrentObservation.stateSerial) { return $denied }
        $approvedSerial = 0L; $currentSerial = 0L
        if (-not [long]::TryParse([string]$ApprovedBaseline.stateSerial, [ref]$approvedSerial) -or
            -not [long]::TryParse([string]$CurrentObservation.stateSerial, [ref]$currentSerial) -or
            $approvedSerial -lt 0 -or $approvedSerial -ne $currentSerial) { return $denied }
    } elseif ($ApprovedBaseline.stateLineage -or $CurrentObservation.stateLineage -or $ApprovedBaseline.stateDigest -or $CurrentObservation.stateDigest -or
              $null -ne $ApprovedBaseline.stateSerial -or $null -ne $CurrentObservation.stateSerial) { return $denied }
    $approvedResources = [System.Collections.Generic.Dictionary[string,object]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($resource in $ApprovedBaseline.resources) {
        $id = ([string]$resource.id).TrimEnd('/')
        if ($id -notmatch '(?i)^/subscriptions/[^/]+/' -or $resource.apiVersion -cnotmatch '^\d{4}-\d{2}-\d{2}(?:-preview)?$' -or $resource.digest -notmatch '^[a-fA-F0-9]{64}$' -or $approvedResources.ContainsKey($id)) { return $denied }
        $approvedResources.Add($id, $resource)
    }

    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($resource in $CurrentObservation.resources) {
        $id = ([string]$resource.id).TrimEnd('/')
        if (-not $seen.Add($id) -or -not $approvedResources.ContainsKey($id) -or $resource.apiVersion -cne $approvedResources[$id].apiVersion -or $resource.digest -cne $approvedResources[$id].digest) { return $denied }
    }
    [pscustomobject]@{ allowed = ($seen.Count -eq $approvedResources.Count) }
}

function Test-PlanFreshnessCoverage {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Plan, [Parameter(Mandatory)]$Baseline)
    $denied=[pscustomobject]@{allowed=$false}
    if ($Plan.resource_changes -isnot [array] -or $Baseline.resources -isnot [array]) { return $denied }
    $ids=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach($resource in $Baseline.resources) { [void]$ids.Add(([string]$resource.id).TrimEnd('/')) }
    foreach($change in $Plan.resource_changes) {
        if ($change.mode -ne 'managed') { continue }
        $actions=@($change.change.actions)
        if (($actions -join ',') -ceq 'create' -and -not $change.change.importing) { continue }
        $id=[string]$change.change.before.id
        if (-not $id -and $change.change.importing) { $id=[string]$change.change.importing.id }
        if (-not $id -or -not $ids.Contains($id.TrimEnd('/'))) { return $denied }
    }
    [pscustomobject]@{allowed=$true}
}
