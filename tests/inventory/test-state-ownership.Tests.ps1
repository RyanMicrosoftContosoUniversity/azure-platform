$scriptPath = Join-Path $PSScriptRoot '..\..\scripts\inventory\test-state-ownership.ps1'
if (Test-Path $scriptPath) { . $scriptPath }

Describe 'Existing state ownership review' {
    BeforeEach {
        $script:locations = @(@{ account = 'terraformsaeheus2'; container = 'tf-state-container' })
        $script:list = { param($location) @{ complete = $true; names = @('existing.tfstate') } }
        $script:read = { param($location, $blob) '{"version":4,"resources":[{"mode":"managed","instances":[{"attributes":{"id":"/subscriptions/s/resourceGroups/rg/providers/Example/things/a"}}]}]}' }
        $script:target = '/subscriptions/s/resourceGroups/rg/providers/Example/things/a'
    }

    It 'detects exact existing resource ownership case-insensitively' {
        $result = Test-FoundationStateOwnership -ResourceIds @($script:target.ToUpperInvariant()) -Locations $script:locations -ProposedKey 'new.tfstate' -LocationsComplete -ListBlobs $script:list -ReadBlob $script:read
        $result.eligible | Should Be $false
        @($result.issues | Where-Object code -eq 'already-owned').Count | Should Be 1
    }

    It 'does not mistake a parent resource for the exact resource' {
        $result = Test-FoundationStateOwnership -ResourceIds @('/subscriptions/s/resourceGroups/rg') -Locations $script:locations -ProposedKey 'new.tfstate' -LocationsComplete -ListBlobs $script:list -ReadBlob $script:read
        $result.eligible | Should Be $true
    }

    It 'rejects key collisions and incomplete location coverage' {
        $collision = Test-FoundationStateOwnership -ResourceIds @('/subscriptions/s/resourceGroups/other') -Locations $script:locations -ProposedKey 'existing.tfstate' -LocationsComplete -ListBlobs $script:list -ReadBlob $script:read
        $unknown = Test-FoundationStateOwnership -ResourceIds @('/subscriptions/s/resourceGroups/other') -Locations $script:locations -ProposedKey 'new.tfstate' -ListBlobs $script:list -ReadBlob $script:read
        $collision.eligible | Should Be $false
        $unknown.eligible | Should Be $false
    }

    It 'rejects unreadable and unsupported state instead of ignoring it' {
        foreach ($reader in @({ param($location, $blob) throw 'denied' }, { param($location, $blob) '{"version":99,"resources":[]}' })) {
            $result = Test-FoundationStateOwnership -ResourceIds @('/subscriptions/s/resourceGroups/other') -Locations $script:locations -ProposedKey 'new.tfstate' -LocationsComplete -ListBlobs $script:list -ReadBlob $reader
            $result.eligible | Should Be $false
        }
    }

    It 'rejects opaque, non-ARM and missing managed instance identities' {
        foreach ($attributes in @('{"id":"a-guid-like-provider-identity"}', '{"id":"provider-specific/name"}', '{}')) {
            $state = '{"version":4,"resources":[{"mode":"managed","instances":[{"attributes":' + $attributes + '}]}]}'
            $reader = { param($location, $blob) $state }.GetNewClosure()
            $result = Test-FoundationStateOwnership -ResourceIds @($script:target) -Locations $script:locations -ProposedKey 'new.tfstate' -LocationsComplete -ListBlobs $script:list -ReadBlob $reader
            $result.eligible | Should Be $false
            @($result.issues | Where-Object code -eq 'unreadable-or-unsupported-state').Count | Should Be 1
        }
    }

    It 'rejects a listing explicitly marked incomplete even when it contains blobs' {
        $incomplete = { param($location) @{ complete = $false; names = @('existing.tfstate') } }
        $result = Test-FoundationStateOwnership -ResourceIds @($script:target) -Locations $script:locations -ProposedKey 'new.tfstate' -LocationsComplete -ListBlobs $incomplete -ReadBlob $script:read
        $result.eligible | Should Be $false
        @($result.issues | Where-Object code -eq 'listing-unavailable').Count | Should Be 1
    }

    It 'rejects a denied listing and conflicting resource ownership in multiple states' {
        $denied = Test-FoundationStateOwnership -ResourceIds @($script:target) -Locations $script:locations -ProposedKey 'new.tfstate' -LocationsComplete -ListBlobs { param($location) throw 'denied' } -ReadBlob $script:read
        $duplicate = Test-FoundationStateOwnership -ResourceIds @($script:target) -Locations $script:locations -ProposedKey 'new.tfstate' -LocationsComplete -ListBlobs { param($location) @{ complete = $true; names = @('one.tfstate', 'two.tfstate') } } -ReadBlob $script:read
        $denied.eligible | Should Be $false
        $duplicate.eligible | Should Be $false
        @($duplicate.issues | Where-Object code -eq 'already-owned').Count | Should Be 2
    }

    It 'rejects an absent listing rather than treating it as an empty container' {
        $result = Test-FoundationStateOwnership -ResourceIds @($script:target) -Locations $script:locations -ProposedKey 'new.tfstate' -LocationsComplete -ListBlobs { param($location) } -ReadBlob $script:read
        $result.eligible | Should Be $false
    }

    It 'accepts an explicitly complete empty container' {
        $result = Test-FoundationStateOwnership -ResourceIds @($script:target) -Locations $script:locations -ProposedKey 'new.tfstate' -LocationsComplete -ListBlobs { param($location) @{ complete = $true; names = @() } } -ReadBlob $script:read
        $result.eligible | Should Be $true
    }

    It 'uses login-token authenticated GET requests and follows blob continuation markers' {
        $script:tokenRequests = 0
        Mock Invoke-WebRequest {
            param($Method, $Uri, $Headers)
            if ($Method -ne 'Get') { throw 'Unexpected request method.' }
            if ($Uri -match 'comp=list' -and $Uri -notmatch 'marker=') {
                [pscustomobject]@{ Content = ([char]0xfeff)+'<?xml version="1.0" encoding="utf-8"?><EnumerationResults ServiceEndpoint="https://terraformsaeheus2.blob.core.windows.net/" ContainerName="tf-state-container"><Blobs><Blob><Name>folder</Name><Properties><ResourceType>directory</ResourceType></Properties></Blob><Blob><Name>one.tfstate</Name><Properties><ResourceType>file</ResourceType></Properties></Blob></Blobs><NextMarker>next</NextMarker></EnumerationResults>' }
            } elseif ($Uri -match 'comp=list') {
                [pscustomobject]@{ Content = '<EnumerationResults ServiceEndpoint="https://terraformsaeheus2.blob.core.windows.net/" ContainerName="tf-state-container"><Blobs><Blob><Name>two.tfstate</Name></Blob></Blobs><NextMarker /></EnumerationResults>' }
            } else {
                [pscustomobject]@{ Content = ([char]0xfeff)+'{"version":4,"resources":[]}' }
            }
        }
        $result = Test-FoundationStateOwnership -ResourceIds @($script:target) -Locations $script:locations -ProposedKey 'new.tfstate' -LocationsComplete -GetStorageToken { $script:tokenRequests++; 'test-token' }
        $result.eligible | Should Be $true
        Assert-MockCalled Invoke-WebRequest -Times 4 -Exactly
        $script:tokenRequests | Should Be 1
    }

    It 'rejects listings for a different location or with ambiguous pagination' {
        foreach ($content in @(
            '<EnumerationResults ServiceEndpoint="https://other.blob.core.windows.net/" ContainerName="tf-state-container"><Blobs /><NextMarker /></EnumerationResults>',
            '<EnumerationResults ServiceEndpoint="https://terraformsaeheus2.blob.core.windows.net/" ContainerName="other"><Blobs /><NextMarker /></EnumerationResults>',
            '<EnumerationResults ServiceEndpoint="https://terraformsaeheus2.blob.core.windows.net/" ContainerName="tf-state-container"><Blobs /><NextMarker /><NextMarker /></EnumerationResults>',
            '<EnumerationResults ServiceEndpoint="https://terraformsaeheus2.blob.core.windows.net/" ContainerName="tf-state-container"><Blobs><Unexpected /></Blobs><NextMarker /></EnumerationResults>'
        )) {
            Mock Invoke-WebRequest { [pscustomobject]@{Content=$content} }
            $result=Test-FoundationStateOwnership -ResourceIds @($script:target) -Locations $script:locations -ProposedKey 'new.tfstate' -LocationsComplete -GetStorageToken { 'test-token' }
            $result.eligible | Should Be $false
            @($result.issues | Where-Object code -eq 'listing-unavailable').Count | Should Be 1
        }
    }

    It 'treats a directory marker at the proposed state key as a collision' {
        Mock Invoke-WebRequest {
            [pscustomobject]@{Content='<EnumerationResults ServiceEndpoint="https://terraformsaeheus2.blob.core.windows.net/" ContainerName="tf-state-container"><Blobs><Blob><Name>new.tfstate</Name><Properties><ResourceType>directory</ResourceType></Properties></Blob></Blobs><NextMarker /></EnumerationResults>'}
        }
        $result=Test-FoundationStateOwnership -ResourceIds @($script:target) -Locations $script:locations -ProposedKey 'new.tfstate' -LocationsComplete -GetStorageToken { 'test-token' }
        $result.eligible | Should Be $false
        @($result.issues | Where-Object code -eq 'key-collision').Count | Should Be 1
        Assert-MockCalled Invoke-WebRequest -Times 1 -Exactly -Scope It
    }
}
