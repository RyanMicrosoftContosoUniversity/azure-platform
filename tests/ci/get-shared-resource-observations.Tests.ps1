. (Join-Path $PSScriptRoot '..\..\scripts\ci\get-shared-resource-observations.ps1')

Describe 'Read-only protected resource observations' {
    BeforeEach {
        $script:id='/subscriptions/s/resourceGroups/shared/providers/Microsoft.Network/virtualNetworks/hub'
        $script:items=@(@{id=$script:id;category='networking';apiVersion='2024-01-01'})
    }
    It 'hashes equivalent object content consistently without returning resource bodies' {
        $first={param($uri) '{"id":"'+$script:id+'","properties":{"b":2,"a":1}}'}
        $second={param($uri) '{"properties":{"a":1,"b":2},"id":"'+$script:id+'"}'}
        $a=Get-SharedResourceObservations -Resources $script:items -ArmGet $first
        $b=Get-SharedResourceObservations -Resources $script:items -ArmGet $second
        $a.readSucceeded | Should Be $true
        $a.coverageComplete | Should Be $false
        $a.resources[0].digest | Should Be $b.resources[0].digest
        ($null -eq $a.resources[0].PSObject.Properties['properties']) | Should Be $true
    }
    It 'detects actual changes and preserves array order' {
        $one={param($uri) '{"id":"'+$script:id+'","properties":{"values":[1,2]}}'}
        $two={param($uri) '{"id":"'+$script:id+'","properties":{"values":[2,1]}}'}
        $a=Get-SharedResourceObservations -Resources $script:items -ArmGet $one
        $b=Get-SharedResourceObservations -Resources $script:items -ArmGet $two
        $a.resources[0].digest | Should Not Be $b.resources[0].digest
        $firstString={param($uri) '{"id":"'+$script:id+'","properties":{"value":"first"}}'}
        $secondString={param($uri) '{"id":"'+$script:id+'","properties":{"value":"second"}}'}
        $a=Get-SharedResourceObservations -Resources $script:items -ArmGet $firstString
        $b=Get-SharedResourceObservations -Resources $script:items -ArmGet $secondString
        $a.resources[0].digest | Should Not Be $b.resources[0].digest
    }
    It 'fails closed for missing access, invalid scope, duplicate records and malformed responses' {
        $get={param($uri) throw 'Forbidden'}
        (Get-SharedResourceObservations -Resources $script:items -ArmGet $get).readSucceeded | Should Be $false
        $get={param($uri) '{"id":"/subscriptions/s/resourceGroups/other"}'}
        (Get-SharedResourceObservations -Resources $script:items -ArmGet $get).readSucceeded | Should Be $false
        $get={param($uri) '{"id":"'+$script:id+'","id":"'+$script:id+'"}'}
        (Get-SharedResourceObservations -Resources $script:items -ArmGet $get).readSucceeded | Should Be $false
        (Get-SharedResourceObservations -Resources @($script:items[0],$script:items[0]) -ArmGet $get).readSucceeded | Should Be $false
    }
}
