. (Join-Path $PSScriptRoot '..\..\scripts\ci\get-backend-state-fingerprint.ps1')

Describe 'Read-only backend state fingerprint' {
    BeforeEach {
        $script:key='workloads/example.tfstate'
        $script:state='{"version":4,"lineage":"11111111-1111-1111-1111-111111111111","serial":7,"resources":[]}'
    }
    It 'returns only a state fingerprint and observes changes even at the same serial' {
        $one={param($uri) @{status=200;content=$script:state}}
        $two={param($uri) @{status=200;content=$script:state.Replace('"resources":[]','"resources":[],"fixture":true')}}
        $a=Get-BackendStateFingerprint -Key $script:key -StorageGet $one
        $b=Get-BackendStateFingerprint -Key $script:key -StorageGet $two
        $a.available | Should Be $true
        $a.exists | Should Be $true
        $a.stateKey | Should Be $script:key
        $a.serial | Should Be 7
        $a.digest | Should Not Be $b.digest
        ($null -eq $a.PSObject.Properties['content']) | Should Be $true
    }
    It 'distinguishes a missing key from denied or malformed state' {
        $missing={param($uri) @{status=404;errorCode='BlobNotFound'}}
        $r=Get-BackendStateFingerprint -Key $script:key -StorageGet $missing
        $r.available | Should Be $true; $r.exists | Should Be $false
        $denied={param($uri) @{status=403}}
        (Get-BackendStateFingerprint -Key $script:key -StorageGet $denied).available | Should Be $false
        $missingContainer={param($uri) @{status=404;errorCode='ContainerNotFound'}}
        (Get-BackendStateFingerprint -Key $script:key -StorageGet $missingContainer).available | Should Be $false
        $bad={param($uri) @{status=200;content='{"version":4,"serial":7}'}}
        (Get-BackendStateFingerprint -Key $script:key -StorageGet $bad).available | Should Be $false
    }
    It 'refuses traversal or an unexpected status without requesting content' {
        $script:called=$false;$get={param($uri) $script:called=$true; @{status=200;content=$script:state}}
        (Get-BackendStateFingerprint -Key '../other.tfstate' -StorageGet $get).available | Should Be $false
        $script:called | Should Be $false
    }
}
