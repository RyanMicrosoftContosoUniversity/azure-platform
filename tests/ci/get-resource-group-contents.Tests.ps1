. (Join-Path $PSScriptRoot '..\..\scripts\ci\get-resource-group-contents.ps1')

Describe 'Read-only resource group contents' {
    BeforeEach {
        $script:group='/subscriptions/sub/resourceGroups/workload'
        $script:one="$($script:group)/providers/Microsoft.Storage/storageAccounts/one"
        $script:two="$($script:group)/providers/Microsoft.Storage/storageAccounts/two"
        $script:requests=[System.Collections.Generic.List[string]]::new()
    }
    It 'collects every page within the exact group using GET evidence' {
        $get={param($uri) $script:requests.Add($uri); if ($script:requests.Count -eq 1) { return @{value=@(@{id=$script:one});nextLink="https://management.azure.com$($script:group)/resources?api-version=2021-04-01&skip=next"} }; return @{value=@(@{id=$script:two})} }
        $result=Get-ResourceGroupContents -GroupId $script:group -ArmGet $get
        $result.listingComplete | Should Be $true
        $result.coverageComplete | Should Be $false
        @($result.resourceIds).Count | Should Be 2
        $script:requests.Count | Should Be 2
    }
    It 'fails closed on unavailable, duplicate, foreign or truncated records' {
        foreach ($page in @(@{value=@(@{id=$script:one},@{id=$script:one})},@{value=@(@{id='/subscriptions/sub/resourceGroups/other/providers/X/y/z'})},@{value=@(@{id="$($script:group)/providers/"})},@{},@{value=@();nextLink='https://example.invalid/path'})) {
            $get={param($uri) $page}
            (Get-ResourceGroupContents -GroupId $script:group -ArmGet $get).listingComplete | Should Be $false
        }
        $get={param($uri) throw 'Forbidden'}
        (Get-ResourceGroupContents -GroupId $script:group -ArmGet $get).listingComplete | Should Be $false
    }
    It 'rejects continuation links outside the group collection, repeated links and non-HTTPS URLs' {
        foreach ($link in @('http://management.azure.com/path',"https://management.azure.com$($script:group)?api-version=2021-04-01", "https://management.azure.com@evil.example$($script:group)/resources?x=1")) {
            $get={param($uri) @{value=@();nextLink=$link}}
            (Get-ResourceGroupContents -GroupId $script:group -ArmGet $get).listingComplete | Should Be $false
        }
        $repeat="https://management.azure.com$($script:group)/resources?skip=same"
        $get={param($uri) @{value=@();nextLink=$repeat}}
        (Get-ResourceGroupContents -GroupId $script:group -ArmGet $get).listingComplete | Should Be $false
    }
}
