function Test-BackendKey {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Backend,
        [Parameter(Mandatory)][string]$Stack,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Assignments,
        [Parameter(Mandatory)]$Listing,
        [Parameter(Mandatory)][ValidateSet('new','adopted')][string]$Mode
    )
    $denied = [pscustomobject]@{ allowed = $false }
    if ($Backend.account -ine 'terraformsaeheus2' -or $Backend.container -ine 'tf-state-container' -or -not $Backend.key -or $Backend.key -match '(^/|\\|(^|/)\.\.?(/|$))' -or -not $Stack) { return $denied }
    if ($Listing.complete -isnot [bool] -or -not $Listing.complete -or $null -eq $Listing.keys) { return $denied }
    $owners = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $stackKeys = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $seenAssignments = [System.Collections.Generic.Dictionary[string,System.Collections.Generic.HashSet[string]]]::new([StringComparer]::OrdinalIgnoreCase)
    $verified = $false
    foreach ($assignment in $Assignments) {
        if (-not $assignment.stack -or -not $assignment.key -or $assignment.verified -isnot [bool]) { return $denied }
        if (-not $seenAssignments.ContainsKey([string]$assignment.stack)) {
            $seenAssignments.Add([string]$assignment.stack, [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal))
        }
        if (-not $seenAssignments[[string]$assignment.stack].Add([string]$assignment.key)) { return $denied }
        if ([string]::Equals([string]$assignment.key, [string]$Backend.key, [StringComparison]::Ordinal)) {
            [void]$owners.Add([string]$assignment.stack)
            if ($assignment.stack -ieq $Stack -and $assignment.verified) { $verified = $true }
        }
        if ($assignment.stack -ieq $Stack) { [void]$stackKeys.Add([string]$assignment.key) }
    }
    if ($owners.Count -gt 1 -or ($owners.Count -eq 1 -and -not $owners.Contains($Stack)) -or $stackKeys.Count -gt 1 -or ($stackKeys.Count -eq 1 -and -not $stackKeys.Contains([string]$Backend.key))) { return $denied }
    $present = @($Listing.keys | Where-Object { [string]::Equals([string]$_, [string]$Backend.key, [StringComparison]::Ordinal) }).Count -gt 0
    if ($Mode -eq 'new' -and ($present -or $verified)) { return $denied }
    if ($Mode -eq 'adopted' -and (-not $present -or -not $verified -or $owners.Count -ne 1)) { return $denied }
    [pscustomobject]@{ allowed = $true }
}
