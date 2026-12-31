. (Join-Path $PSScriptRoot '..\..\scripts\ci\get-backend-key-listing.ps1')

Describe 'Read-only existing backend key listing' {
    BeforeEach {
        $script:calls=[System.Collections.Generic.List[string]]::new()
        $script:start='<EnumerationResults ServiceEndpoint="https://terraformsaeheus2.blob.core.windows.net/" ContainerName="tf-state-container"><Blobs>'
        $script:end='</Blobs><NextMarker /></EnumerationResults>'
    }
    It 'lists all blob pages using only the configured backend' {
        $get={param($uri) $script:calls.Add($uri); if($script:calls.Count -eq 1){return $script:start+'<Blob><Name>one.tfstate</Name></Blob></Blobs><NextMarker>next&amp;page</NextMarker></EnumerationResults>'}; return $script:start+'<Blob><Name>two.tfstate</Name></Blob>'+$script:end}
        $result=Get-BackendKeyListing -StorageGet $get
        $result.complete | Should Be $true
        @($result.keys).Count | Should Be 2
        $script:calls[1] | Should Match 'marker=next%26page'
    }
    It 'fails closed for missing pages, duplicate names, repeated markers and denied access' {
        $get={param($uri) throw 'Forbidden'}
        (Get-BackendKeyListing -StorageGet $get).complete | Should Be $false
        $get={param($uri) $script:start+'<Blob><Name>one</Name></Blob><Blob><Name>one</Name></Blob>'+$script:end}
        (Get-BackendKeyListing -StorageGet $get).complete | Should Be $false
        $get={param($uri) $script:start+'</Blobs><NextMarker>repeat</NextMarker></EnumerationResults>'}
        (Get-BackendKeyListing -StorageGet $get).complete | Should Be $false
        $get={param($uri) '<EnumerationResults><Blobs /></EnumerationResults>'}
        (Get-BackendKeyListing -StorageGet $get).complete | Should Be $false
    }
    It 'rejects external entities instead of resolving them' {
        $get={param($uri) '<!DOCTYPE x [<!ENTITY x SYSTEM "file:///nonexistent">]><EnumerationResults>&x;</EnumerationResults>'}
        (Get-BackendKeyListing -StorageGet $get).complete | Should Be $false
    }
    It 'accepts UTF-8 byte-order marks in a decoded XML response' {
        $get={param($uri) ([char]0xfeff)+'<?xml version="1.0" encoding="utf-8"?>'+$script:start+$script:end}
        (Get-BackendKeyListing -StorageGet $get).complete | Should Be $true
    }
}
