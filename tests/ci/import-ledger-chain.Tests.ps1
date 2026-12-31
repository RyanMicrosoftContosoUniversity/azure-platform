. (Join-Path $PSScriptRoot '..\..\scripts\ci\test-import-ledger-chain.ps1')

Describe 'Import ledger chain validation' {
    BeforeEach {
        $script:zero='0'*64
        $script:event='11111111-1111-1111-1111-111111111111'
        $script:lineage='22222222-2222-2222-2222-222222222222'
        $script:pending=[ordered]@{sequence=1;previousDigest=$script:zero;kind='pending';eventId=$script:event;stack='dashboards';state='resource-groups/dashboards.tfstate';planDigest=('a'*64)}
        $payload=$script:pending | ConvertTo-Json -Compress
        $digest=Get-ImportLedgerPayloadDigest -Payload $payload
        $script:first=[pscustomobject]@{payload=$payload;digest=$digest}
        $verified=[ordered]@{sequence=2;previousDigest=$digest;kind='verified';eventId=$script:event;stack='dashboards';state='resource-groups/dashboards.tfstate';planDigest=('a'*64);lineage=$script:lineage;importSerial=3;noChangePlanDigest=('b'*64);verificationDigest=('c'*64)}
        $secondPayload=$verified | ConvertTo-Json -Compress
        $script:second=[pscustomobject]@{payload=$secondPayload;digest=(Get-ImportLedgerPayloadDigest -Payload $secondPayload)}
        $script:anchor=[pscustomobject]@{sequence=2;digest=$script:second.digest}
    }

    It 'validates the exact ordered records against a supplied anchor' {
        $result=Test-ImportLedgerChain -Records @($script:first,$script:second) -Anchor $script:anchor
        $result.valid | Should Be $true
        $result.pendingCount | Should Be 0
        $result.verifiedCount | Should Be 1
    }
    It 'reports an interrupted pending import without treating it as verified' {
        $anchor=[pscustomobject]@{sequence=1;digest=$script:first.digest}
        $result=Test-ImportLedgerChain -Records @($script:first) -Anchor $anchor
        $result.valid | Should Be $true
        $result.pendingCount | Should Be 1
    }
    It 'rejects missing anchors, deleted records, tampering and rollback' {
        (Test-ImportLedgerChain -Records @($script:first,$script:second) -Anchor $null).valid | Should Be $false
        (Test-ImportLedgerChain -Records @($script:second) -Anchor $script:anchor).valid | Should Be $false
        (Test-ImportLedgerChain -Records @($script:first) -Anchor $script:anchor).valid | Should Be $false
        $changed=[pscustomobject]@{payload=($script:first.payload+' ');digest=$script:first.digest}
        (Test-ImportLedgerChain -Records @($changed,$script:second) -Anchor $script:anchor).valid | Should Be $false
    }
    It 'rejects verification for another plan or without a matching pending event' {
        $verified=$script:second.payload | ConvertFrom-Json
        $verified.planDigest='d'*64
        $payload=$verified | ConvertTo-Json -Compress
        $bad=[pscustomobject]@{payload=$payload;digest=(Get-ImportLedgerPayloadDigest -Payload $payload)}
        $anchor=[pscustomobject]@{sequence=2;digest=$bad.digest}
        (Test-ImportLedgerChain -Records @($script:first,$bad) -Anchor $anchor).valid | Should Be $false
        $verified.sequence=1;$verified.previousDigest=$script:zero
        $payload=$verified | ConvertTo-Json -Compress
        $orphan=[pscustomobject]@{payload=$payload;digest=(Get-ImportLedgerPayloadDigest -Payload $payload)}
        (Test-ImportLedgerChain -Records @($orphan) -Anchor ([pscustomobject]@{sequence=1;digest=$orphan.digest})).valid | Should Be $false
    }
    It 'rejects malformed types, duplicate event IDs and unsupported fields' {
        $pending=$script:first.payload | ConvertFrom-Json -AsHashtable;$pending.sequence='1';$payload=$pending | ConvertTo-Json -Compress
        $record=[pscustomobject]@{payload=$payload;digest=(Get-ImportLedgerPayloadDigest -Payload $payload)}
        (Test-ImportLedgerChain -Records @($record) -Anchor ([pscustomobject]@{sequence=1;digest=$record.digest})).valid | Should Be $false
        $pending=$script:first.payload | ConvertFrom-Json -AsHashtable;$pending.extra='unexpected';$payload=$pending | ConvertTo-Json -Compress
        $record=[pscustomobject]@{payload=$payload;digest=(Get-ImportLedgerPayloadDigest -Payload $payload)}
        (Test-ImportLedgerChain -Records @($record) -Anchor ([pscustomobject]@{sequence=1;digest=$record.digest})).valid | Should Be $false
        $pending=$script:first.payload | ConvertFrom-Json -AsHashtable;$pending.sequence=3;$pending.previousDigest=$script:second.digest
        $payload=$pending | ConvertTo-Json -Compress;$record=[pscustomobject]@{payload=$payload;digest=(Get-ImportLedgerPayloadDigest -Payload $payload)}
        (Test-ImportLedgerChain -Records @($script:first,$script:second,$record) -Anchor ([pscustomobject]@{sequence=3;digest=$record.digest})).valid | Should Be $false
    }
    It 'accepts an explicitly anchored empty history' {
        (Test-ImportLedgerChain -Records @() -Anchor ([pscustomobject]@{sequence=0;digest=$script:zero})).valid | Should Be $true
    }
    It 'rejects sharing a state between different stack identities' {
        $pending=$script:first.payload | ConvertFrom-Json -AsHashtable
        $pending.sequence=3;$pending.previousDigest=$script:second.digest
        $pending.eventId='33333333-3333-3333-3333-333333333333';$pending.stack='other';$pending.planDigest='d'*64
        $payload=$pending | ConvertTo-Json -Compress
        $record=[pscustomobject]@{payload=$payload;digest=(Get-ImportLedgerPayloadDigest -Payload $payload)}
        (Test-ImportLedgerChain -Records @($script:first,$script:second,$record) -Anchor ([pscustomobject]@{sequence=3;digest=$record.digest})).valid | Should Be $false
    }
}
