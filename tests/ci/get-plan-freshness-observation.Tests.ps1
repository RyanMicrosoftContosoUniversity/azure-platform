. (Join-Path $PSScriptRoot '..\..\scripts\ci\get-plan-freshness-observation.ps1')
. (Join-Path $PSScriptRoot '..\..\scripts\ci\test-plan-freshness.ps1')

Describe 'Read-only plan freshness observation' {
    BeforeEach {
        $script:id='/subscriptions/s/resourceGroups/r/providers/Example/widgets/a'
        $script:items=@(@{id=$script:id;category='dependencies';apiVersion='2024-01-01'})
        $script:getState={param($uri) @{status=200;content='{"version":4,"lineage":"11111111-1111-1111-1111-111111111111","serial":7,"resources":[]}'}}
        $script:getResource={param($uri) '{"id":"'+$script:id+'","properties":{"value":1}}'}
    }
    It 'combines exact state and approved-resource observations without returning contents' {
        $r=Get-PlanFreshnessObservation -Key 'test/example.tfstate' -Resources $script:items -ScopeComplete -StorageGet $script:getState -ArmGet $script:getResource
        $r.complete | Should Be $true
        $r.stateExists | Should Be $true
        $r.stateSerial | Should Be 7
        @($r.resources).Count | Should Be 1
        ($null -eq $r.PSObject.Properties['content']) | Should Be $true
    }
    It 'fails closed for unestablished scope, denied state or missing resource access' {
        $called=$false;$noCall={param($uri) $script:called=$true; throw 'unexpected'};$script:called=$false
        (Get-PlanFreshnessObservation -Key 'test/example.tfstate' -Resources $script:items -StorageGet $noCall -ArmGet $noCall).complete | Should Be $false
        $script:called | Should Be $false
        $denied={param($uri) @{status=403}}
        (Get-PlanFreshnessObservation -Key 'test/example.tfstate' -Resources $script:items -ScopeComplete -StorageGet $denied -ArmGet $script:getResource).complete | Should Be $false
        $unavailable={param($uri) throw 'Forbidden'}
        (Get-PlanFreshnessObservation -Key 'test/example.tfstate' -Resources $script:items -ScopeComplete -StorageGet $script:getState -ArmGet $unavailable).complete | Should Be $false
    }
    It 'records an authenticated missing state with an empty approved scope' {
        $missing={param($uri) @{status=404;errorCode='BlobNotFound'}}
        $r=Get-PlanFreshnessObservation -Key 'test/new.tfstate' -Resources @() -ScopeComplete -StorageGet $missing
        $r.complete | Should Be $true
        $r.stateExists | Should Be $false
        @($r.resources).Count | Should Be 0
    }
    It 'detects actual observed resource and state changes against the approved baseline' {
        $baseline=Get-PlanFreshnessObservation -Key 'test/example.tfstate' -Resources $script:items -ScopeComplete -StorageGet $script:getState -ArmGet $script:getResource
        $baseline | Add-Member -NotePropertyName planDigest -NotePropertyValue ('a'*64)
        $current=Get-PlanFreshnessObservation -Key 'test/example.tfstate' -Resources $script:items -ScopeComplete -StorageGet $script:getState -ArmGet $script:getResource
        (Test-PlanFreshness -ApprovedBaseline $baseline -CurrentObservation $current -PlanDigest ('a'*64) -StateKey 'test/example.tfstate').allowed | Should Be $true
        $changedResource={param($uri) '{"id":"'+$script:id+'","properties":{"value":2}}'}
        $current=Get-PlanFreshnessObservation -Key 'test/example.tfstate' -Resources $script:items -ScopeComplete -StorageGet $script:getState -ArmGet $changedResource
        (Test-PlanFreshness -ApprovedBaseline $baseline -CurrentObservation $current -PlanDigest ('a'*64) -StateKey 'test/example.tfstate').allowed | Should Be $false
        $changedState={param($uri) @{status=200;content='{"version":4,"lineage":"11111111-1111-1111-1111-111111111111","serial":8,"resources":[]}'}}
        $current=Get-PlanFreshnessObservation -Key 'test/example.tfstate' -Resources $script:items -ScopeComplete -StorageGet $changedState -ArmGet $script:getResource
        (Test-PlanFreshness -ApprovedBaseline $baseline -CurrentObservation $current -PlanDigest ('a'*64) -StateKey 'test/example.tfstate').allowed | Should Be $false
    }
}
