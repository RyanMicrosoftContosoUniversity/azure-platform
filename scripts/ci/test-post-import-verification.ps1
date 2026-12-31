function Test-PostImportVerification {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Store, [Parameter(Mandatory)][string]$Stack, [Parameter(Mandatory)][string]$State, [Parameter(Mandatory)]$CurrentState)
    $denied = [pscustomobject]@{ allowed = $false }
    if (-not $Stack -or -not $State -or $Store.available -isnot [bool] -or -not $Store.available -or
        $Store.integrityValid -isnot [bool] -or -not $Store.integrityValid -or $null -eq $Store.events -or
        $CurrentState.exists -isnot [bool] -or $CurrentState.available -isnot [bool] -or -not $CurrentState.available -or $CurrentState.stateKey -cne $State) { return $denied }
    $absent = -not $CurrentState.exists
    $currentSerial = 0L
    if ($absent) {
        if ($CurrentState.lineage -or $null -ne $CurrentState.serial -or $CurrentState.digest) { return $denied }
    } else {
        $lineage=[guid]::Empty
        if (-not [guid]::TryParse([string]$CurrentState.lineage,[ref]$lineage) -or $null -eq $CurrentState.serial -or
            -not [long]::TryParse([string]$CurrentState.serial, [ref]$currentSerial) -or $currentSerial -lt 0) { return $denied }
    }
    $plans = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($event in $Store.events) {
        if (-not $event.stack -or -not $event.state) { return $denied }
        if ($event.stack -cne $Stack -and $event.state -cne $State) { continue }
        if ($absent) { return $denied }
        if ($event.stack -cne $Stack -or $event.state -cne $State -or $event.status -cne 'verified' -or
            -not $event.lineage -or $event.lineage -cne $CurrentState.lineage -or $event.planDigest -cnotmatch '^[a-f0-9]{64}$' -or
            -not $plans.Add([string]$event.planDigest) -or $null -eq $event.importSerial -or -not $event.verification) { return $denied }
        $importSerial = 0L
        if (-not [long]::TryParse([string]$event.importSerial, [ref]$importSerial) -or $importSerial -lt 0 -or $importSerial -gt $currentSerial) { return $denied }
        $verification = $event.verification
        foreach ($flag in @('success','noChanges','integrityValid')) {
            if ($verification.$flag -isnot [bool] -or -not $verification.$flag) { return $denied }
        }
        if ($verification.lineage -cne $event.lineage -or [string]$verification.importSerial -cne [string]$event.importSerial -or
            $verification.planDigest -cne $event.planDigest) { return $denied }
    }
    [pscustomobject]@{ allowed = $true }
}
