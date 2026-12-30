$scriptPath = Join-Path $PSScriptRoot '..\..\scripts\inventory\get-inventory.ps1'
$unsafePath = Join-Path $PSScriptRoot 'unsafe.json'
if (Test-Path $scriptPath) { . $scriptPath }

Describe 'Read-only foundation inventory' {
    BeforeEach {
        $script:graphCalls = @()
        $script:armCalls = @()
        $script:graph = {
            param($subscription, $token)
            $script:graphCalls += [pscustomobject]@{ Subscription = $subscription; Token = $token }
            if (-not $token) {
                @{ data = @(@{ id = '/subscriptions/sub-a/resourceGroups/rg-a/providers/Example/widgets/a'; type = 'Example/widgets' }); skipToken = 'next' }
            } else {
                @{ data = @(@{ id = '/subscriptions/sub-a/resourceGroups/rg-a/providers/Example/widgets/b'; type = 'Example/widgets' }) }
            }
        }
        $script:arm = {
            param($uri)
            $script:armCalls += $uri
            @{ value = @() }
        }
    }

    It 'collects every graph page within the specified subscription and records coverage gaps' {
        $result = Get-FoundationInventory -SubscriptionId 'sub-a' -OutputPath (Join-Path $TestDrive 'inventory.json') -GraphQuery $script:graph -ArmGet $script:arm
        @($result.resources).Count | Should Be 2
        @($result.inventoryRecords | Where-Object { $_.classification -ne 'pending' }).Count | Should Be 0
        @($result.inventoryRecords).Count | Should Be 2
        @($script:graphCalls).Count | Should Be 2
        @($script:graphCalls | Where-Object Subscription -ne 'sub-a').Count | Should Be 0
        @($result.coverage | Where-Object status -eq 'incomplete').Count | Should BeGreaterThan 0
        @($script:armCalls | Where-Object { $_ -notmatch '(?i)^/subscriptions/sub-a(?:/|\?)' }).Count | Should Be 0
    }

    It 'follows ARM pagination rather than treating a partial page as complete' {
        $script:arm = {
            param($uri)
            $script:armCalls += $uri
            if ($uri -match 'skip=2') {
                @{ value = @(@{ id = '/subscriptions/sub-a/resourceGroups/two' }) }
            } elseif ($uri -match '/resourcegroups\?') {
                @{ value = @(@{ id = '/subscriptions/sub-a/resourceGroups/one' }); nextLink = '/subscriptions/sub-a/resourcegroups?api-version=2021-04-01&skip=2' }
            } else { @{ value = @() } }
        }
        $result = Get-FoundationInventory -SubscriptionId 'sub-a' -OutputPath (Join-Path $TestDrive 'pages.json') -GraphQuery $script:graph -ArmGet $script:arm
        @($result.resourceGroups).Count | Should Be 2
    }

    It 'records inaccessible sources as incomplete instead of claiming complete results' {
        $script:arm = { param($uri) throw 'Forbidden' }
        $result = Get-FoundationInventory -SubscriptionId 'sub-a' -OutputPath (Join-Path $TestDrive 'denied.json') -GraphQuery $script:graph -ArmGet $script:arm
        @($result.coverage | Where-Object { $_.status -eq 'incomplete' -and $_.source -eq 'resourceGroups' }).Count | Should Be 1
    }

    It 'retains in-scope controls while flagging inherited or built-in controls for review' {
        $script:arm = {
            param($uri)
            if ($uri -match 'roleAssignments') {
                @{ value = @(@{ id = '/subscriptions/sub-a/providers/Microsoft.Authorization/roleAssignments/local' }, @{ id = '/providers/Microsoft.Management/managementGroups/parent/providers/Microsoft.Authorization/roleAssignments/inherited' }) }
            } else { @{ value = @() } }
        }
        $result = Get-FoundationInventory -SubscriptionId 'sub-a' -OutputPath (Join-Path $TestDrive 'inherited.json') -GraphQuery $script:graph -ArmGet $script:arm
        @($result.roleAssignments).Count | Should Be 1
        @($result.coverage | Where-Object { $_.source -eq 'roleAssignments' -and $_.status -eq 'incomplete' }).Count | Should Be 1
    }

    It 'treats a truncated graph response without a continuation token as incomplete' {
        $script:graph = { param($subscription, $token) @{ data = @(@{ id = '/subscriptions/sub-a/resourceGroups/rg/providers/Example/widgets/a' }); resultTruncated = $true } }
        $result = Get-FoundationInventory -SubscriptionId 'sub-a' -OutputPath (Join-Path $TestDrive 'truncated.json') -GraphQuery $script:graph -ArmGet $script:arm
        @($result.resources).Count | Should Be 0
        @($result.coverage | Where-Object { $_.source -eq 'resources' -and $_.status -eq 'incomplete' }).Count | Should Be 1
    }

    It 'uses a fixed Resource Graph query endpoint and ARM GET without mutation calls' {
        $tokens = $null; $errors = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($scriptPath, [ref]$tokens, [ref]$errors)
        $commands = @($ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Invoke-RestMethod' }, $true))
        $commands.Count | Should Be 2
        @($commands | Where-Object { $_.Extent.Text -match '-Method Get' }).Count | Should Be 1
        @($commands | Where-Object { $_.Extent.Text -match '-Method Post' -and $_.Extent.Text -match 'management\.azure\.com/providers/Microsoft\.ResourceGraph/resources\?' }).Count | Should Be 1
        $azCommands = @($ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'az' }, $true))
        @($azCommands | Where-Object { $_.Extent.Text -notmatch 'az account get-access-token' }).Count | Should Be 0
    }

    It 'rejects records outside the selected subscription' {
        $script:graph = { param($subscription, $token) @{ data = @(@{ id = '/subscriptions/other/resourceGroups/rg/providers/Example/widgets/a' }) } }
        $result = Get-FoundationInventory -SubscriptionId 'sub-a' -OutputPath (Join-Path $TestDrive 'scope.json') -GraphQuery $script:graph -ArmGet $script:arm
        @($result.resources).Count | Should Be 0
        @($result.coverage | Where-Object { $_.source -eq 'resources' -and $_.status -eq 'incomplete' }).Count | Should Be 1
    }

    It 'rejects an output inside the repository' {
        $blocked = $false
        try { Get-FoundationInventory -SubscriptionId 'sub-a' -OutputPath $unsafePath -GraphQuery $script:graph -ArmGet $script:arm } catch { $blocked = $true }
        $blocked | Should Be $true
    }
}
