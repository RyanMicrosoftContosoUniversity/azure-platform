$path = Join-Path $PSScriptRoot '..\..\scripts\ci\test-fabric-telemetry-baseline.ps1'
if (Test-Path $path) { . $path }

Describe 'Fabric pause-app telemetry baseline' {
    BeforeEach { $script:workspace='/subscriptions/s/resourceGroups/g/providers/Microsoft.OperationalInsights/workspaces/Fabric-LAW'; $script:digest='a'*64; $script:evidence=@{available=$true;verified=$true;sourceDigest=$script:digest;workspace=$script:workspace;formerWorkspaceReferenced=$false} }
    It 'permits an unrelated stack and a verified current association' {
        (Test-FabricTelemetryBaseline -AffectedStack $false -Evidence @{} -CurrentSourceDigest '' -ExpectedWorkspaceId $script:workspace).allowed | Should Be $true
        (Test-FabricTelemetryBaseline -AffectedStack $true -Evidence $script:evidence -CurrentSourceDigest $script:digest -ExpectedWorkspaceId $script:workspace).allowed | Should Be $true
    }
    It 'blocks unavailable, stale, unreconciled and former-workspace evidence' {
        foreach($change in @(@{available=$false},@{verified=$false},@{sourceDigest='old'},@{formerWorkspaceReferenced=$true},@{workspace='former'})) {
            $evidence=$script:evidence.Clone();foreach($key in $change.Keys){$evidence[$key]=$change[$key]}
            (Test-FabricTelemetryBaseline -AffectedStack $true -Evidence $evidence -CurrentSourceDigest $script:digest -ExpectedWorkspaceId $script:workspace).allowed | Should Be $false
        }
    }
    It 'rejects ambiguous workspace identity and string booleans' {
        $script:evidence.workspace='fabric-law'
        (Test-FabricTelemetryBaseline -AffectedStack $true -Evidence $script:evidence -CurrentSourceDigest $script:digest -ExpectedWorkspaceId $script:workspace).allowed | Should Be $false
        $script:evidence.workspace=$script:workspace; $script:evidence.formerWorkspaceReferenced='false'
        (Test-FabricTelemetryBaseline -AffectedStack $true -Evidence $script:evidence -CurrentSourceDigest $script:digest -ExpectedWorkspaceId $script:workspace).allowed | Should Be $false
    }
    It 'requires an unambiguous stack classification and blocks missing evidence for the affected stack' {
        foreach ($classification in @('false', 0)) {
            (Test-FabricTelemetryBaseline -AffectedStack $classification -Evidence $script:evidence -CurrentSourceDigest $script:digest -ExpectedWorkspaceId $script:workspace).allowed | Should Be $false
        }
        (Test-FabricTelemetryBaseline -AffectedStack $true -CurrentSourceDigest $script:digest -ExpectedWorkspaceId $script:workspace).allowed | Should Be $false
        (Test-FabricTelemetryBaseline -AffectedStack $false).allowed | Should Be $true
    }
    It 'does not accept an unrelated workspace even when the evidence and expected ID match' {
        $other='/subscriptions/s/resourceGroups/g/providers/Microsoft.OperationalInsights/workspaces/former-workspace'
        $script:evidence.workspace=$other
        (Test-FabricTelemetryBaseline -AffectedStack $true -Evidence $script:evidence -CurrentSourceDigest $script:digest -ExpectedWorkspaceId $other).allowed | Should Be $false
    }
}
