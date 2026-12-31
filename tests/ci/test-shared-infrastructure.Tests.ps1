$path=Join-Path $PSScriptRoot '..\..\scripts\ci\test-shared-infrastructure.ps1'
if (Test-Path $path) { . $path }

Describe 'Protected shared infrastructure comparison' {
    BeforeEach {
        $script:coverage=@('networking','dns','bastion','fabric-law','policies','backend','dependencies')
        $script:resources=@(
            @{category='networking';id='/subscriptions/s/resourceGroups/shared/providers/Microsoft.Network/virtualNetworks/hub';apiVersion='2024-01-01';digest=('a'*64)},
            @{category='fabric-law';id='/subscriptions/s/resourceGroups/fabric-rg/providers/Microsoft.OperationalInsights/workspaces/Fabric-LAW';apiVersion='2024-01-01';digest=('b'*64)},
            @{category='backend';id='/subscriptions/s/resourceGroups/terraform-foundation-rg/providers/Microsoft.Storage/storageAccounts/terraformsaeheus2';apiVersion='2024-01-01';digest=('c'*64)},
            @{category='backend';id='/subscriptions/s/resourceGroups/terraform-foundation-rg/providers/Microsoft.Storage/storageAccounts/terraformsaeheus2/blobServices/default/containers/tf-state-container';apiVersion='2024-01-01';digest=('d'*64)}
        )
        $script:baseline=@{complete=$true;categories=$script:coverage;resources=$script:resources}
        $script:current=@{complete=$true;categories=$script:coverage;resources=$script:resources}
    }
    It 'accepts complete equal protected-resource observations' {
        (Test-SharedInfrastructure -Baseline $script:baseline -Current $script:current -ExpectedSubscription 's').allowed | Should Be $true
    }
    It 'blocks changes, removals, additions and unavailable reads' {
        $changed=@($script:resources | ForEach-Object {$_.Clone()});$changed[0].digest='f'*64
        $extra=@($script:resources)+@(@{category='networking';id='/subscriptions/s/resourceGroups/shared/providers/Microsoft.Network/virtualNetworks/new';apiVersion='2024-01-01';digest=('e'*64)})
        foreach($current in @(
            @{complete=$false;categories=$script:coverage;resources=$script:resources},
            @{complete=$true;categories=$script:coverage;resources=@()},
            @{complete=$true;categories=$script:coverage;resources=$changed},
            @{complete=$true;categories=$script:coverage;resources=$extra}
        )) { (Test-SharedInfrastructure -Baseline $script:baseline -Current $current -ExpectedSubscription 's').allowed | Should Be $false }
    }
    It 'blocks incomplete coverage, duplicate observations and string flags' {
        $current=$script:current.Clone();$current.categories=@('networking','dns')
        (Test-SharedInfrastructure -Baseline $script:baseline -Current $current -ExpectedSubscription 's').allowed | Should Be $false
        $current=$script:current.Clone();$current.resources=@($script:resources[0],$script:resources[0])
        (Test-SharedInfrastructure -Baseline $script:baseline -Current $current -ExpectedSubscription 's').allowed | Should Be $false
        $current=$script:current.Clone();$current.complete='true'
        (Test-SharedInfrastructure -Baseline $script:baseline -Current $current -ExpectedSubscription 's').allowed | Should Be $false
    }
    It 'requires Fabric-LAW and the configured backend account and container in the baseline' {
        foreach($index in @(1,2,3)) {
            $baseline=$script:baseline.Clone();$baseline.resources=@(for($i=0;$i -lt $script:resources.Count;$i++){if($i -ne $index){$script:resources[$i]}})
            (Test-SharedInfrastructure -Baseline $baseline -Current $baseline -ExpectedSubscription 's').allowed | Should Be $false
        }
        (Test-SharedInfrastructure -Baseline $script:baseline -Current $script:current -ExpectedSubscription 'other').allowed | Should Be $false
    }
}
