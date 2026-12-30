$scriptPath = Join-Path $PSScriptRoot '..\..\scripts\inventory\get-stack-map.ps1'
if (Test-Path $scriptPath) { . $scriptPath }

Describe 'Resource-to-stack proposal' {
    It 'keeps the backend external and proposes workspaces and role assignments to shared stacks' {
        $items = @(
            @{ id = '/subscriptions/s/resourceGroups/terraform-rg/providers/Microsoft.Storage/storageAccounts/terraformsaeheus2'; type = 'Microsoft.Storage/storageAccounts'; resourceGroup = 'terraform-rg' },
            @{ id = '/subscriptions/s/resourceGroups/rg/providers/Microsoft.OperationalInsights/workspaces/log'; type = 'Microsoft.OperationalInsights/workspaces'; resourceGroup = 'rg' },
            @{ id = '/subscriptions/s/providers/Microsoft.Authorization/roleAssignments/role'; type = 'Microsoft.Authorization/roleAssignments' }
        )
        $result = Get-FoundationStackMap -Records $items
        ($result.records | Where-Object id -eq $items[0].id).classification | Should Be 'external'
        ($result.records | Where-Object id -eq $items[1].id).stack | Should Be 'shared-observability'
        ($result.records | Where-Object id -eq $items[2].id).stack | Should Be 'governance'
    }

    It 'keeps the moved backend and its new resource group outside workload ownership' {
        $group='/subscriptions/s/resourceGroups/terraform-foundation-rg'
        $items=@(
            @{id=$group;type='Microsoft.Resources/resourceGroups';resourceGroup='terraform-foundation-rg'},
            @{id="$group/providers/Microsoft.Storage/storageAccounts/terraformsaeheus2";type='Microsoft.Storage/storageAccounts';resourceGroup='terraform-foundation-rg'},
            @{id="$group/providers/Microsoft.KeyVault/vaults/example";type='Microsoft.KeyVault/vaults';resourceGroup='terraform-foundation-rg'}
        )
        $result=Get-FoundationStackMap -Records $items
        @($result.records|Where-Object {$_.classification -ne 'external'}).Count | Should Be 0
    }

    It 'fails closed for duplicate ownership, duplicate keys and unresolved subscription-scoped records' {
        $items = @(@{ id = '/subscriptions/s/providers/Example/things/a'; type = 'Example/things' })
        $existing = @(
            @{ id = '/subscriptions/s/resourceGroups/rg/providers/Example/things/a'; stack = 'one' },
            @{ id = '/subscriptions/s/resourceGroups/rg/providers/Example/things/a'; stack = 'two' }
        )
        $keys = @(@{ stack = 'one'; key = 'same.tfstate' }, @{ stack = 'two'; key = 'same.tfstate' })
        $result = Get-FoundationStackMap -Records $items -ExistingAssignments $existing -StackKeys $keys
        @($result.issues | Where-Object code -eq 'duplicate-ownership').Count | Should BeGreaterThan 0
        @($result.issues | Where-Object code -eq 'duplicate-key').Count | Should BeGreaterThan 0
        ($result.records | Select-Object -First 1).classification | Should Be 'unresolved'
    }

    It 'flags groups containing both shared and workload proposals for review' {
        $items = @(
            @{ id = '/subscriptions/s/resourceGroups/rg/providers/Microsoft.OperationalInsights/workspaces/log'; type = 'Microsoft.OperationalInsights/workspaces'; resourceGroup = 'rg' },
            @{ id = '/subscriptions/s/resourceGroups/rg/providers/Example/things/a'; type = 'Example/things'; resourceGroup = 'rg' }
        )
        $result = Get-FoundationStackMap -Records $items
        @($result.issues | Where-Object code -eq 'mixed-ownership-group').Count | Should Be 1
        ($result.records | Where-Object id -eq $items[1].id).stack | Should Be 'resource-group/rg'
    }

    It 'preserves an existing shared assignment rather than defaulting by resource group' {
        $id = '/subscriptions/s/resourceGroups/rg/providers/Example/things/a'
        $result = Get-FoundationStackMap -Records @(@{ id = $id; type = 'Example/things'; resourceGroup = 'rg' }) -ExistingAssignments @(@{ id = $id; stack = 'shared-networking' })
        ($result.records | Select-Object -First 1).stack | Should Be 'shared-networking'
    }

    It 'flags an existing non-observability workspace proposal and multiple keys for one stack' {
        $id = '/subscriptions/s/resourceGroups/rg/providers/Microsoft.OperationalInsights/workspaces/log'
        $result = Get-FoundationStackMap -Records @(@{ id = $id; type = 'Microsoft.OperationalInsights/workspaces'; resourceGroup = 'rg' }) -ExistingAssignments @(@{ id = $id; stack = 'resource-groups/rg' }) -StackKeys @(@{ stack = 'x'; key = 'one' }, @{ stack = 'x'; key = 'two' })
        @($result.issues | Where-Object code -eq 'workspace-assignment-exception').Count | Should Be 1
        @($result.issues | Where-Object code -eq 'multiple-stack-keys').Count | Should Be 1
    }

    It 'keeps held assignments unresolved even when a proposed stack exists' {
        $id = '/subscriptions/s/resourceGroups/rg/providers/Example/things/a'
        $result = Get-FoundationStackMap -Records @(@{ id = $id; type = 'Example/things'; resourceGroup = 'rg' }) -ExistingAssignments @(@{ id = $id; stack = 'shared-networking'; classification = 'unresolved'; reason = 'Service ownership unverified.' })
        $result.records[0].stack | Should Be 'shared-networking'
        $result.records[0].classification | Should Be 'unresolved'
    }

    It 'keeps a previously discovered but currently missing record unresolved' {
        $id = '/subscriptions/s/resourceGroups/rg/providers/Example/things/a'
        $result = Get-FoundationStackMap -Records @(@{ id = $id; type = 'Example/things'; resourceGroup = 'rg'; classification = 'unresolved'; reason = 'Not present in the latest discovery.' })
        $result.records[0].classification | Should Be 'unresolved'
        $result.records[0].reason | Should Be 'Not present in the latest discovery.'
    }
}
