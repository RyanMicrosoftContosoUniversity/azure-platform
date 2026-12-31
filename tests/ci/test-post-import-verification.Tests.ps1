$path = Join-Path $PSScriptRoot '..\..\scripts\ci\test-post-import-verification.ps1'
if (Test-Path $path) { . $path }
. (Join-Path $PSScriptRoot '..\..\scripts\ci\get-backend-state-fingerprint.ps1')

Describe 'Post-import verification gate' {
    BeforeEach {
        $script:event=@{ stack='pilot'; state='state-a'; planDigest=('a'*64); status='verified'; lineage='11111111-1111-1111-1111-111111111111'; importSerial=4; verification=@{success=$true;noChanges=$true;lineage='11111111-1111-1111-1111-111111111111';importSerial=4;planDigest=('a'*64);integrityValid=$true} }
        $script:store=@{available=$true;integrityValid=$true;events=@($script:event)}
        $script:current=@{available=$true;stateKey='state-a';exists=$true;lineage='11111111-1111-1111-1111-111111111111';serial=6}
    }
    It 'allows an initial import with a complete empty store and a verified event after later ordinary changes' {
        (Test-PostImportVerification -Store @{available=$true;integrityValid=$true;events=@()} -Stack 'pilot' -State 'state-a' -CurrentState $script:current).allowed | Should Be $true
        (Test-PostImportVerification -Store $script:store -Stack 'pilot' -State 'state-a' -CurrentState $script:current).allowed | Should Be $true
    }
    It 'blocks pending, failed, tampered or mismatched verification and unavailable evidence' {
        foreach($change in @(@{status='pending'},@{verification=@{success=$false}},@{verification=@{success=$true;noChanges=$true;lineage='other';importSerial=4;planDigest=('a'*64);integrityValid=$true}},@{verification=@{success=$true;noChanges=$true;lineage='11111111-1111-1111-1111-111111111111';importSerial=4;planDigest='other';integrityValid=$true}},@{verification=@{success=$true;noChanges=$true;lineage='11111111-1111-1111-1111-111111111111';importSerial=4;planDigest=('a'*64);integrityValid=$false}})) {
            $event=$script:event.Clone();foreach($key in $change.Keys){$event[$key]=$change[$key]}; $store=@{available=$true;integrityValid=$true;events=@($event)}
            (Test-PostImportVerification -Store $store -Stack 'pilot' -State 'state-a' -CurrentState $script:current).allowed | Should Be $false
        }
        (Test-PostImportVerification -Store @{available=$false} -Stack 'pilot' -State 'state-a' -CurrentState $script:current).allowed | Should Be $false
    }
    It 'blocks mismatched state, rolled-back serial and coerced integrity flags' {
        (Test-PostImportVerification -Store $script:store -Stack 'pilot' -State 'state-b' -CurrentState $script:current).allowed | Should Be $false
        (Test-PostImportVerification -Store $script:store -Stack 'pilot' -State 'state-a' -CurrentState @{available=$true;stateKey='state-a';exists=$true;lineage='11111111-1111-1111-1111-111111111111';serial=3}).allowed | Should Be $false
        $script:store.integrityValid='false'
        (Test-PostImportVerification -Store $script:store -Stack 'pilot' -State 'state-a' -CurrentState $script:current).allowed | Should Be $false
    }
    It 'allows a proven absent target only when there are no events for its stack or state' {
        $absent=@{available=$true;stateKey='new-key';exists=$false;lineage=$null;serial=$null;digest=$null}
        $empty=@{available=$true;integrityValid=$true;events=@()}
        (Test-PostImportVerification -Store $empty -Stack 'pilot' -State 'new-key' -CurrentState $absent).allowed | Should Be $true
        $absent.stateKey='state-a'
        (Test-PostImportVerification -Store $script:store -Stack 'pilot' -State 'state-a' -CurrentState $absent).allowed | Should Be $false
        $absent.stateKey='new-key'
        $absent.available=$false
        (Test-PostImportVerification -Store $empty -Stack 'pilot' -State 'new-key' -CurrentState $absent).allowed | Should Be $false
        $absent.available=$true; $absent.lineage='unexpected'
        (Test-PostImportVerification -Store $empty -Stack 'pilot' -State 'new-key' -CurrentState $absent).allowed | Should Be $false
    }
    It 'rejects malformed or unavailable existing state and malformed plan digests' {
        foreach($change in @(@{available=$false},@{exists=$null},@{lineage='not-a-guid'},@{stateKey='other'})) {
            $current=$script:current.Clone();foreach($key in $change.Keys){$current[$key]=$change[$key]}
            (Test-PostImportVerification -Store $script:store -Stack 'pilot' -State 'state-a' -CurrentState $current).allowed | Should Be $false
        }
        $event=$script:event.Clone();$event.planDigest='invalid';$store=@{available=$true;integrityValid=$true;events=@($event)}
        (Test-PostImportVerification -Store $store -Stack 'pilot' -State 'state-a' -CurrentState $script:current).allowed | Should Be $false
    }
    It 'rejects duplicate import events for the same approved plan' {
        $store=@{available=$true;integrityValid=$true;events=@($script:event,$script:event.Clone())}
        (Test-PostImportVerification -Store $store -Stack 'pilot' -State 'state-a' -CurrentState $script:current).allowed | Should Be $false
    }
    It 'accepts the read-only backend fingerprint and blocks an unreadable state' {
        $get={param($uri) @{status=200;content='{"version":4,"lineage":"11111111-1111-1111-1111-111111111111","serial":6,"resources":[]}'}}
        $current=Get-BackendStateFingerprint -Key 'state-a' -StorageGet $get
        (Test-PostImportVerification -Store $script:store -Stack 'pilot' -State 'state-a' -CurrentState $current).allowed | Should Be $true
        $denied={param($uri) @{status=403}}
        $current=Get-BackendStateFingerprint -Key 'state-a' -StorageGet $denied
        (Test-PostImportVerification -Store $script:store -Stack 'pilot' -State 'state-a' -CurrentState $current).allowed | Should Be $false
    }
}
