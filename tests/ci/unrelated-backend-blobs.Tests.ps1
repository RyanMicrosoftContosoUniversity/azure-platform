. (Join-Path $PSScriptRoot '..\..\scripts\ci\unrelated-backend-blobs.ps1')

Describe 'Unrelated backend blob comparison' {
    BeforeEach {
        $script:calls=0
        $script:prefix='<EnumerationResults ServiceEndpoint="https://terraformsaeheus2.blob.core.windows.net/" ContainerName="tf-state-container"><Blobs>'
        $script:suffix='</Blobs><NextMarker /></EnumerationResults>'
        $script:blob='<Blob><Name>shared.tfstate</Name><Properties><Etag>0x123</Etag><Content-Length>42</Content-Length></Properties></Blob>'
        $script:target='<Blob><Name>pilot.tfstate</Name><Properties><Etag>0x456</Etag><Content-Length>99</Content-Length></Properties></Blob>'
    }
    It 'observes unrelated blobs twice without retrieving contents or including the target' {
        $get={param($uri) $script:calls++; if($uri -notmatch 'comp=list'){throw 'unexpected request'}; $script:prefix+$script:blob+$script:target+$script:suffix}
        $snapshot=Get-UnrelatedBackendBlobs -TargetKey 'pilot.tfstate' -StorageGet $get
        $snapshot.complete | Should Be $true
        $script:calls | Should Be 2
        @($snapshot.blobs).Count | Should Be 1
        $snapshot.blobs[0].name | Should Be 'shared.tfstate'
        (Test-UnrelatedBackendBlobs -Baseline $snapshot -Current $snapshot -TargetKey 'pilot.tfstate').allowed | Should Be $true
    }
    It 'rejects changed, missing, added or improperly excluded blobs' {
        $get={param($uri) $script:prefix+$script:blob+$script:target+$script:suffix}
        $baseline=Get-UnrelatedBackendBlobs -TargetKey 'pilot.tfstate' -StorageGet $get
        $get={param($uri) $script:prefix+($script:blob -replace '0x123','0x999')+$script:target+$script:suffix}
        $changed=Get-UnrelatedBackendBlobs -TargetKey 'pilot.tfstate' -StorageGet $get
        (Test-UnrelatedBackendBlobs -Baseline $baseline -Current $changed -TargetKey 'pilot.tfstate').allowed | Should Be $false
        (Test-UnrelatedBackendBlobs -Baseline $baseline -Current $baseline -TargetKey 'other.tfstate').allowed | Should Be $false
        $get={param($uri) $script:prefix+$script:target+$script:suffix}
        $missing=Get-UnrelatedBackendBlobs -TargetKey 'pilot.tfstate' -StorageGet $get
        (Test-UnrelatedBackendBlobs -Baseline $baseline -Current $missing -TargetKey 'pilot.tfstate').allowed | Should Be $false
        (Test-UnrelatedBackendBlobs -Baseline $missing -Current $baseline -TargetKey 'pilot.tfstate').allowed | Should Be $false
        $roundtrip=$baseline | ConvertTo-Json -Depth 10 | ConvertFrom-Json
        (Test-UnrelatedBackendBlobs -Baseline $roundtrip -Current $baseline -TargetKey 'pilot.tfstate').allowed | Should Be $true
    }
    It 'fails closed on inconsistent listings, invalid metadata and denied reads' {
        $get={param($uri) $script:calls++; if($script:calls -eq 1){$script:prefix+$script:blob+$script:suffix}else{$script:prefix+$script:suffix}}
        (Get-UnrelatedBackendBlobs -TargetKey 'pilot.tfstate' -StorageGet $get).complete | Should Be $false
        $get={param($uri) $script:prefix+($script:blob -replace '<Etag>0x123</Etag>','')+$script:suffix}
        (Get-UnrelatedBackendBlobs -TargetKey 'pilot.tfstate' -StorageGet $get).complete | Should Be $false
        $get={param($uri) $script:prefix+$script:blob+'</Blobs><NextMarker /><NextMarker>hidden</NextMarker></EnumerationResults>'}
        (Get-UnrelatedBackendBlobs -TargetKey 'pilot.tfstate' -StorageGet $get).complete | Should Be $false
        $get={param($uri) throw 'Forbidden'}
        (Get-UnrelatedBackendBlobs -TargetKey 'pilot.tfstate' -StorageGet $get).complete | Should Be $false
    }
    It 'handles paginated listings and rejects duplicate names or repeated markers' {
        $get={param($uri) if($uri -match 'marker=next'){return $script:prefix+$script:target+$script:suffix};$script:prefix+$script:blob+'</Blobs><NextMarker>next</NextMarker></EnumerationResults>'}
        (Get-UnrelatedBackendBlobs -TargetKey 'pilot.tfstate' -StorageGet $get).complete | Should Be $true
        $get={param($uri) $script:prefix+$script:blob+$script:blob+$script:suffix}
        (Get-UnrelatedBackendBlobs -TargetKey 'pilot.tfstate' -StorageGet $get).complete | Should Be $false
        $get={param($uri) $script:prefix+'</Blobs><NextMarker>next</NextMarker></EnumerationResults>'}
        (Get-UnrelatedBackendBlobs -TargetKey 'pilot.tfstate' -StorageGet $get).complete | Should Be $false
    }
}
