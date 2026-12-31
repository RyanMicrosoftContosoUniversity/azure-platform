function Get-ImportLedgerPayloadDigest {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Payload)
    $bytes=[Text.Encoding]::UTF8.GetBytes($Payload)
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()
}

function Test-ImportLedgerChain {
    [CmdletBinding()]
    param([Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Records, [AllowNull()]$Anchor)
    $denied=[pscustomobject]@{valid=$false}
    try {
        if ($null -eq $Anchor -or ($Anchor.sequence -isnot [int] -and $Anchor.sequence -isnot [long]) -or
            $Anchor.sequence -lt 0 -or $Anchor.sequence -ne $Records.Count -or
            $Anchor.digest -isnot [string] -or $Anchor.digest -cnotmatch '^[a-f0-9]{64}$' -or $Records.Count -gt 100000) { return $denied }
        $previous='0'*64
        $events=@{}; $openStates=@{}; $plans=@{}; $stackByState=@{}; $stateByStack=@{}; $verifiedCount=0
        for($index=0;$index -lt $Records.Count;$index++) {
            $record=$Records[$index]
            if($record.payload -isnot [string] -or $record.payload.Length -gt 100000 -or
                $record.digest -isnot [string] -or $record.digest -cnotmatch '^[a-f0-9]{64}$' -or
                (Get-ImportLedgerPayloadDigest -Payload $record.payload) -cne $record.digest) { return $denied }
            $document=[System.Text.Json.JsonDocument]::Parse([string]$record.payload)
            try {
                if($document.RootElement.ValueKind -ne [System.Text.Json.JsonValueKind]::Object) { return $denied }
                $values=@{}; $names=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
                foreach($property in $document.RootElement.EnumerateObject()) {
                    if(-not $names.Add($property.Name)) { return $denied }
                    $values[$property.Name]=$property.Value
                }
                foreach($field in @('previousDigest','kind','eventId','stack','state','planDigest')) {
                    if(-not $names.Contains($field) -or $values[$field].ValueKind -ne [System.Text.Json.JsonValueKind]::String) { return $denied }
                }
                $sequence=0L
                if(-not $names.Contains('sequence') -or $values.sequence.ValueKind -ne [System.Text.Json.JsonValueKind]::Number -or
                    -not $values.sequence.TryGetInt64([ref]$sequence) -or $sequence -ne ($index+1)) { return $denied }
                $kind=$values.kind.GetString(); $eventId=$values.eventId.GetString(); $stack=$values.stack.GetString()
                $state=$values.state.GetString(); $plan=$values.planDigest.GetString(); $guid=[guid]::Empty
                if($values.previousDigest.GetString() -cne $previous -or
                    -not [guid]::TryParseExact($eventId,'D',[ref]$guid) -or $guid.ToString() -cne $eventId -or
                    $stack -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$' -or
                    $state -cnotmatch '^[A-Za-z0-9._/-]+$' -or $state -match '(^/|/$|//|(^|/)\.\.?(/|$))' -or
                    $plan -cnotmatch '^[a-f0-9]{64}$') { return $denied }
                $stateId=$stack+"`n"+$state; $planId=$stateId+"`n"+$plan
                if(($stackByState.ContainsKey($state) -and $stackByState[$state] -cne $stack) -or
                    ($stateByStack.ContainsKey($stack) -and $stateByStack[$stack] -cne $state)) { return $denied }
                $stackByState[$state]=$stack; $stateByStack[$stack]=$state
                if($kind -ceq 'pending') {
                    if($names.Count -ne 7 -or $events.ContainsKey($eventId) -or $openStates.ContainsKey($stateId) -or $plans.ContainsKey($planId)) { return $denied }
                    $events[$eventId]=@{stack=$stack;state=$state;plan=$plan;verified=$false}
                    $openStates[$stateId]=$eventId; $plans[$planId]=$true
                } elseif($kind -ceq 'verified') {
                    if($names.Count -ne 11 -or -not $events.ContainsKey($eventId) -or $events[$eventId].verified -or
                        $events[$eventId].stack -cne $stack -or $events[$eventId].state -cne $state -or $events[$eventId].plan -cne $plan) { return $denied }
                    foreach($field in @('lineage','noChangePlanDigest','verificationDigest')) {
                        if(-not $names.Contains($field) -or $values[$field].ValueKind -ne [System.Text.Json.JsonValueKind]::String) { return $denied }
                    }
                    $lineage=$values.lineage.GetString();$lineageGuid=[guid]::Empty;$serial=0L
                    if(-not [guid]::TryParseExact($lineage,'D',[ref]$lineageGuid) -or $lineageGuid.ToString() -cne $lineage -or
                        -not $names.Contains('importSerial') -or $values.importSerial.ValueKind -ne [System.Text.Json.JsonValueKind]::Number -or
                        -not $values.importSerial.TryGetInt64([ref]$serial) -or $serial -lt 0 -or
                        $values.noChangePlanDigest.GetString() -cnotmatch '^[a-f0-9]{64}$' -or
                        $values.verificationDigest.GetString() -cnotmatch '^[a-f0-9]{64}$') { return $denied }
                    $events[$eventId].verified=$true;[void]$openStates.Remove($stateId);$verifiedCount++
                } else { return $denied }
                $previous=[string]$record.digest
            } finally { $document.Dispose() }
        }
        if($previous -cne $Anchor.digest) { return $denied }
        [pscustomobject]@{valid=$true;pendingCount=$openStates.Count;verifiedCount=$verifiedCount}
    } catch { $denied }
}
