$ownershipPath = Join-Path $PSScriptRoot '..\..\scripts\ci\test-plan-ownership.ps1'
$groupPath = Join-Path $PSScriptRoot '..\..\scripts\ci\test-group-deletion.ps1'
if (Test-Path $ownershipPath) { . $ownershipPath }
if (Test-Path $groupPath) { . $groupPath }

Describe 'Workload plan safety' {
    BeforeEach {
        $script:id = '/subscriptions/s/resourceGroups/rg/providers/Example/things/a'
        $script:record = @{ id = $script:id; owner = 'workload'; classification = 'verified'; protected = $false }
    }

    It 'allows only changes to verified workload-owned resources' {
        $plan = @{ resource_changes = @(@{ address = 'azapi_resource.example'; mode = 'managed'; change = @{ actions = @('update'); before = @{ id = $script:id }; after = @{ id = $script:id } } }) }
        (Test-PlanOwnership -Plan $plan -StackName 'workload' -OwnershipRecords @($script:record) -OwnershipComplete).allowed | Should Be $true
    }

    It 'blocks replacement of protected, foreign-owned or unresolved resources' {
        $plan = @{ resource_changes = @(@{ address = 'azapi_resource.example'; mode = 'managed'; change = @{ actions = @('delete', 'create'); before = @{ id = $script:id }; after = @{ id = $script:id } } }) }
        foreach ($record in @(
            @{ id = $script:id; owner = 'workload'; classification = 'verified'; protected = $true },
            @{ id = $script:id; owner = 'shared'; classification = 'verified'; protected = $false },
            @{ id = $script:id; owner = 'workload'; classification = 'unresolved'; protected = $false }
        )) { (Test-PlanOwnership -Plan $plan -StackName 'workload' -OwnershipRecords @($record) -OwnershipComplete).allowed | Should Be $false }
    }

    It 'blocks resource-group deletion when actual contents or dependencies are unknown' {
        $group = '/subscriptions/s/resourceGroups/rg'
        $untracked = "$group/providers/Example/things/untracked"
        $missingRead = Test-GroupDeletion -GroupId $group -ListedResources @($script:id) -ApprovedResourceIds @($script:id) -DependenciesComplete:$false -InventoryComplete:$false
        $cascade = Test-GroupDeletion -GroupId $group -ListedResources @($script:id, $untracked) -ApprovedResourceIds @($script:id) -DependenciesComplete -InventoryComplete
        $missingRead.allowed | Should Be $false
        $cascade.allowed | Should Be $false
    }

    It 'allows only an explicitly scoped new resource and rejects an unknown parent' {
        $change=@{address='azapi_resource.new';mode='managed';change=@{actions=@('create');before=$null;after=@{type='Example/things@2024-01-01';name='new';parent_id='/subscriptions/s/resourceGroups/rg'};after_unknown=@{id=$true}}}
        $record=@{address='azapi_resource.new';owner='workload';classification='verified';protected=$false;plannedCreate=$true;approvedType='Example/things@2024-01-01';approvedName='new';approvedParentId='/subscriptions/s/resourceGroups/rg'}
        (Test-PlanOwnership -Plan @{resource_changes=@($change)} -StackName 'workload' -OwnershipRecords @($record) -OwnershipComplete).allowed | Should Be $true
        $unknown=$change.Clone(); $unknown.change=$change.change.Clone(); $unknown.change.after_unknown=@{id=$true;parent_id=$true}
        (Test-PlanOwnership -Plan @{resource_changes=@($unknown)} -StackName 'workload' -OwnershipRecords @($record) -OwnershipComplete).allowed | Should Be $false
    }

    It 'allows a group delete only when the complete approved scope has no external dependents' {
        $group='/subscriptions/s/resourceGroups/rg'
        (Test-GroupDeletion -GroupId $group -ListedResources @($script:id) -ApprovedResourceIds @($script:id) -DependenciesComplete -InventoryComplete).allowed | Should Be $true
        (Test-GroupDeletion -GroupId $group -ListedResources @($script:id) -ApprovedResourceIds @($script:id) -BlockingDependencies @(@{id='external'}) -DependenciesComplete -InventoryComplete).allowed | Should Be $false
    }

    It 'rejects malformed or ambiguous action sequences' {
        foreach($actions in @(@('no-op','delete'), @('create','update'), @('delete','delete'))) {
            $plan=@{resource_changes=@(@{address='azapi_resource.example';mode='managed';change=@{actions=$actions;before=@{id=$script:id};after=@{id=$script:id}}})}
            (Test-PlanOwnership -Plan $plan -StackName 'workload' -OwnershipRecords @($script:record) -OwnershipComplete).allowed | Should Be $false
        }
    }
    It 'rejects string-valued protection and planned-creation evidence' {
        $change=@{address='azapi_resource.example';mode='managed';change=@{actions=@('update');before=@{id=$script:id};after=@{id=$script:id}}}
        $record=$script:record.Clone();$record.protected='false'
        (Test-PlanOwnership -Plan @{resource_changes=@($change)} -StackName 'workload' -OwnershipRecords @($record) -OwnershipComplete).allowed | Should Be $false
        $change=@{address='azapi_resource.new';mode='managed';change=@{actions=@('create');before=$null;after=@{type='Example/things@2024-01-01';name='new';parent_id='/subscriptions/s/resourceGroups/rg'};after_unknown=@{id=$true}}}
        $record=@{address='azapi_resource.new';owner='workload';classification='verified';protected=$false;plannedCreate='true';approvedType='Example/things@2024-01-01';approvedName='new';approvedParentId='/subscriptions/s/resourceGroups/rg'}
        (Test-PlanOwnership -Plan @{resource_changes=@($change)} -StackName 'workload' -OwnershipRecords @($record) -OwnershipComplete).allowed | Should Be $false
    }
    It 'verifies ownership for no-op imports rather than treating them as ordinary no-ops' {
        $change=@{address='azapi_resource.example';mode='managed';change=@{actions=@('no-op');importing=@{id=$script:id};before=$null;after=@{id=$script:id}}}
        (Test-PlanOwnership -Plan @{resource_changes=@($change)} -StackName 'workload' -OwnershipRecords @($script:record) -OwnershipComplete).allowed | Should Be $true
        $foreign=$script:record.Clone();$foreign.owner='shared'
        (Test-PlanOwnership -Plan @{resource_changes=@($change)} -StackName 'workload' -OwnershipRecords @($foreign) -OwnershipComplete).allowed | Should Be $false
        $change.change.importing=@{id='/subscriptions/s/resourceGroups/other/providers/Example/things/a'}
        (Test-PlanOwnership -Plan @{resource_changes=@($change)} -StackName 'workload' -OwnershipRecords @($script:record) -OwnershipComplete).allowed | Should Be $false
    }
    It 'enforces ownership for AzureRM changes without relying on provider-specific fields' {
        $change=@{address='azurerm_storage_account.workload';mode='managed';change=@{actions=@('delete');before=@{id=$script:id};after=$null}}
        $plan=@{resource_changes=@($change)}
        (Test-PlanOwnership -Plan $plan -StackName 'workload' -OwnershipRecords @($script:record) -OwnershipComplete).allowed | Should Be $true
        foreach($record in @(
            @{id=$script:id;owner='shared';classification='verified';protected=$true},
            @{id=$script:id;owner='other';classification='verified';protected=$false},
            @{id=$script:id;owner='workload';classification='unresolved';protected=$false}
        )) { (Test-PlanOwnership -Plan $plan -StackName 'workload' -OwnershipRecords @($record) -OwnershipComplete).allowed | Should Be $false }
        (Test-PlanOwnership -Plan $plan -StackName 'workload' -OwnershipRecords @($script:record)).allowed | Should Be $false
    }
    It 'rejects a group deletion with foreign contents even when the approved scope is otherwise complete' {
        $group='/subscriptions/s/resourceGroups/rg'
        $foreign='/subscriptions/s/resourceGroups/other/providers/Microsoft.Network/virtualNetworks/shared'
        (Test-GroupDeletion -GroupId $group -ListedResources @($script:id,$foreign) -ApprovedResourceIds @($script:id) -DependenciesComplete -InventoryComplete).allowed | Should Be $false
    }
    It 'protects the moved backend group and its resources from workload plans' {
        $group='/subscriptions/s/resourceGroups/terraform-foundation-rg'
        $id="$group/providers/Microsoft.Storage/storageAccounts/terraformsaeheus2"
        (Test-GroupDeletion -GroupId $group -ListedResources @() -ApprovedResourceIds @() -DependenciesComplete -InventoryComplete).allowed | Should Be $false
        $change=@{address='azurerm_storage_account.backend';mode='managed';change=@{actions=@('delete');before=@{id=$id};after=$null}}
        $record=@{id=$id;owner='workload';classification='verified';protected=$false}
        (Test-PlanOwnership -Plan @{resource_changes=@($change)} -StackName 'workload' -OwnershipRecords @($record) -OwnershipComplete).allowed | Should Be $false
        $change=@{address='azapi_resource.new';mode='managed';change=@{actions=@('create');before=$null;after=@{type='Example/things@2024-01-01';name='new';parent_id=$group};after_unknown=@{id=$true}}}
        $record=@{address='azapi_resource.new';owner='workload';classification='verified';protected=$false;plannedCreate=$true;approvedType='Example/things@2024-01-01';approvedName='new';approvedParentId=$group}
        (Test-PlanOwnership -Plan @{resource_changes=@($change)} -StackName 'workload' -OwnershipRecords @($record) -OwnershipComplete).allowed | Should Be $false
    }
}
