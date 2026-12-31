$path = Join-Path $PSScriptRoot '..\..\scripts\ci\test-plan-freshness.ps1'
if (Test-Path $path) { . $path }

Describe 'Approved plan freshness' {
    BeforeEach {
        $script:planDigest='a'*64
        $script:approved=@{ planDigest=$script:planDigest; stateKey='pilot/state.tfstate'; stateExists=$true; stateDigest=('d'*64); stateLineage='11111111-1111-1111-1111-111111111111'; stateSerial=10; resources=@(@{id='/subscriptions/s/resourceGroups/r'; apiVersion='2024-01-01'; digest=('b'*64)}) }
        $script:current=@{ complete=$true; stateKey='pilot/state.tfstate'; stateExists=$true; stateDigest=('d'*64); stateLineage='11111111-1111-1111-1111-111111111111'; stateSerial=10; resources=@(@{id='/subscriptions/s/resourceGroups/r'; apiVersion='2024-01-01'; digest=('b'*64)}) }
    }
    It 'accepts a complete unchanged baseline tied to the same plan' {
        (Test-PlanFreshness -ApprovedBaseline $script:approved -CurrentObservation $script:current -PlanDigest $script:planDigest -StateKey 'pilot/state.tfstate').allowed | Should Be $true
    }
    It 'blocks drift, unavailable refresh, state changes and a substituted plan' {
        $serial=$script:current.Clone();$serial.stateSerial=11
        $state=$script:current.Clone();$state.stateDigest='e'*64
        $changed=$script:current.Clone();$changed.resources=@(@{id='/subscriptions/s/resourceGroups/r';apiVersion='2024-01-01';digest=('c'*64)})
        $version=$script:current.Clone();$version.resources=@(@{id='/subscriptions/s/resourceGroups/r';apiVersion='2023-01-01';digest=('b'*64)})
        foreach($current in @(@{complete=$false},$serial,$state,$changed,$version)) {
            (Test-PlanFreshness -ApprovedBaseline $script:approved -CurrentObservation $current -PlanDigest $script:planDigest -StateKey 'pilot/state.tfstate').allowed | Should Be $false
        }
        (Test-PlanFreshness -ApprovedBaseline $script:approved -CurrentObservation $script:current -PlanDigest 'different' -StateKey 'pilot/state.tfstate').allowed | Should Be $false
    }
    It 'rejects duplicate or malformed observations and incomplete evidence' {
        $duplicate=$script:current.Clone();$duplicate.resources=@($script:current.resources[0],$script:current.resources[0])
        (Test-PlanFreshness -ApprovedBaseline $script:approved -CurrentObservation $duplicate -PlanDigest $script:planDigest -StateKey 'pilot/state.tfstate').allowed | Should Be $false
        $script:current.complete='false'
        (Test-PlanFreshness -ApprovedBaseline $script:approved -CurrentObservation $script:current -PlanDigest $script:planDigest -StateKey 'pilot/state.tfstate').allowed | Should Be $false
        $script:current.complete=$true; $script:current.stateSerial=$null
        (Test-PlanFreshness -ApprovedBaseline $script:approved -CurrentObservation $script:current -PlanDigest $script:planDigest -StateKey 'pilot/state.tfstate').allowed | Should Be $false
    }
    It 'allows a verified absent initial state only while it remains absent' {
        $approved=$script:approved.Clone();$approved.stateExists=$false;$approved.stateDigest=$null;$approved.stateLineage=$null;$approved.stateSerial=$null
        $current=$script:current.Clone();$current.stateExists=$false;$current.stateDigest=$null;$current.stateLineage=$null;$current.stateSerial=$null
        (Test-PlanFreshness -ApprovedBaseline $approved -CurrentObservation $current -PlanDigest $script:planDigest -StateKey 'pilot/state.tfstate').allowed | Should Be $true
        (Test-PlanFreshness -ApprovedBaseline $approved -CurrentObservation $script:current -PlanDigest $script:planDigest -StateKey 'pilot/state.tfstate').allowed | Should Be $false
    }
    It 'rejects matching state contents from a different backend key' {
        $other=$script:current.Clone();$other.stateKey='pilot/other.tfstate'
        (Test-PlanFreshness -ApprovedBaseline $script:approved -CurrentObservation $other -PlanDigest $script:planDigest -StateKey 'pilot/state.tfstate').allowed | Should Be $false
        (Test-PlanFreshness -ApprovedBaseline $script:approved -CurrentObservation $script:current -PlanDigest $script:planDigest -StateKey 'pilot/other.tfstate').allowed | Should Be $false
    }
}
