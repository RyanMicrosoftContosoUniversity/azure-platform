. (Join-Path $PSScriptRoot '..\..\scripts\ci\test-workload-plan.ps1')

$group = '/subscriptions/sub/resourceGroups/app-rg'

function New-Change($Type, $Action, $Id, $Name = 'app-rg') {
    $resource = [pscustomobject]@{ id = $Id; name = $Name; resource_group_name = $null }
    [pscustomobject]@{ address = "$Type.x"; mode = 'managed'; type = $Type
        change = [pscustomobject]@{ actions = @($Action); before = $resource; after = $resource } }
}
function Get-Problem($Action, $Changes) {
    $plan = [pscustomobject]@{ errored = $false; resource_changes = @($Changes) }
    @(Test-WorkloadPlan -Plan $plan -Action $Action -SubscriptionId sub -ResourceGroup app-rg)
}

Describe 'Test-WorkloadPlan' {
    It 'accepts clean import, destroy and create plans, including a resumed create' {
        foreach ($case in @(@('import', 'no-op'), @('destroy', 'delete'), @('create', 'create'))) {
            (Get-Problem $case[0] @((New-Change azurerm_resource_group $case[1] $group),
                    (New-Change azurerm_static_web_app $case[1] "$group/providers/a/b/c"))).Count | Should Be 0
        }
        (Get-Problem create @((New-Change azurerm_resource_group no-op $group),
                (New-Change azurerm_static_web_app create $null))).Count | Should Be 0
    }
    It 'rejects wrong actions, empty plans and resources outside the group' {
        $rg = New-Change azurerm_resource_group delete $group
        (Get-Problem import @($rg)).Count | Should Not Be 0
        (Get-Problem destroy @()).Count | Should Not Be 0
        (Get-Problem destroy @($rg, (New-Change azurerm_static_web_app delete "$group-other/providers/a/b/c"))).Count | Should Not Be 0
        $foreign = New-Change azurerm_static_web_app create $null
        $foreign.change.after.resource_group_name = 'fabric-rg'
        (Get-Problem create @((New-Change azurerm_resource_group create $null), $foreign)).Count | Should Not Be 0
    }
    It 'rejects shared infrastructure and unsupported resource types' {
        $rg = New-Change azurerm_resource_group delete $group
        foreach ($type in 'azurerm_virtual_network', 'azurerm_private_dns_zone', 'azurerm_bastion_host',
            'azurerm_resource_group_policy_assignment', 'azapi_resource') {
            (Get-Problem destroy @($rg, (New-Change $type delete "$group/providers/a/b/c"))).Count | Should Not Be 0
        }
        (Get-Problem destroy @($rg, (New-Change azurerm_log_analytics_workspace delete "$group/providers/x/workspaces/Fabric-LAW"))).Count | Should Not Be 0
    }
    It 'rejects role assignments without an exact verified resource-group target' {
        $rg = New-Change azurerm_resource_group create $group
        $subscriptionRole = New-Change azurerm_role_assignment create $null 'subscription'
        $subscriptionRole.change.after.resource_group_name = $null
        (Get-Problem create @($rg, $subscriptionRole)).Count | Should Not Be 0
        $foreignRole = New-Change azurerm_role_assignment create $null 'foreign'
        $foreignRole.change.after.resource_group_name = 'other-rg'
        (Get-Problem create @($rg, $foreignRole)).Count | Should Not Be 0
    }
}

Describe 'Workload lifecycle pipeline pick list' {
    It 'offers exactly the folders marked as disposable' {
        $root = Join-Path $PSScriptRoot '..\..'
        $yaml = Get-Content -Raw (Join-Path $root 'pipelines\workload-lifecycle.yml')
        $block = [regex]::Match($yaml, '(?s)- name: workload\b.*?values:(.*?)- name: action').Groups[1].Value
        $listed = @([regex]::Matches($block, '(?m)^\s*- (\S+)') | ForEach-Object { $_.Groups[1].Value })
        $marked = @(Get-ChildItem (Join-Path $root 'stacks\resource-groups\*\disposable.json') |
            ForEach-Object { $_.Directory.Name })
        ($listed | Sort-Object) -join ',' | Should Be (($marked | Sort-Object) -join ',')
    }
}

Describe 'Workload lifecycle script refusals' {
    $lifecycle = Join-Path $PSScriptRoot '..\..\scripts\ci\invoke-workload-lifecycle.ps1'

    It 'refuses unmarked workloads and path tricks before calling Azure or Terraform' {
        foreach ($workload in 'fabric-rg', '..', 'terraform-foundation-rg') {
            $message = ''
            try { & $lifecycle -Phase plan -Action destroy -Workload $workload -PlanDirectory $TestDrive } catch { $message = "$_" }
            $message | Should Match 'Invalid workload name|not marked as a disposable'
        }
    }
}
