function Test-WorkloadPlan {
    <# Returns the reasons a plan is unsafe; no output means it passed. #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Plan,
        [Parameter(Mandatory)][ValidateSet('import', 'destroy', 'create')][string]$Action,
        [Parameter(Mandatory)][string]$SubscriptionId,
        [Parameter(Mandatory)][string]$ResourceGroup
    )
    $sharedTypes = '^azurerm_(virtual_network|subnet|bastion_host|private_dns|dns_|.*policy_(definition|assignment|set_definition))|_policy_assignment$'
    $sharedIds = '/(workspaces/Fabric-LAW|storageAccounts/terraformsaeheus2)(/|$)'
    $groupId = "/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroup"
    $allowed = @{ import = @('no-op'); destroy = @('delete'); create = @('create', 'no-op') }[$Action]

    if ($ResourceGroup -eq 'terraform-foundation-rg') { return 'The foundation resource group is protected.' }
    if ($Plan.errored) { return 'Terraform reported an errored plan.' }
    # ForEach-Object, not $changes.address: on an array that resolves to a built-in method.
    $changes = @($Plan.resource_changes | Where-Object { $_ })
    if (-not $changes.Count) { return 'The plan contains no resources.' }
    if (-not @($changes | Where-Object { $_.type -eq 'azurerm_resource_group' }).Count) { 'The workload must include its resource group.' }
    if ($Action -eq 'create' -and -not @($changes | Where-Object { @($_.change.actions) -contains 'create' }).Count) { 'Nothing would be created.' }

    foreach ($item in $changes) {
        $actions = @($item.change.actions) -join ','
        $resource = if ($Action -eq 'create') { $item.change.after } else { $item.change.before }
        if ($actions -cnotin $allowed) { "$($item.address): '$actions' is not allowed for $Action." }
        if ($item.mode -ne 'managed' -or $item.type -notlike 'azurerm_*') { "$($item.address): only AzureRM managed resources are supported." }
        if ($item.type -match $sharedTypes -or "$($resource.id)" -match $sharedIds -or "$($resource.name)" -eq 'Fabric-LAW') {
            "$($item.address): shared infrastructure is not allowed."
        }
        if ($Action -eq 'create') {
            # IDs are unknown before creation, so check the group names instead.
            $field = if ($item.type -eq 'azurerm_resource_group') { 'name' } else { 'resource_group_name' }
            $target = $resource.$field
            $unknown = $item.change.after_unknown
            if ($unknown -is [bool]) { $unknownTarget = $unknown }
            elseif ($null -eq $unknown) { $unknownTarget = $false }
            elseif ($unknown -is [System.Collections.IDictionary] -or $unknown -is [pscustomobject]) {
                $flag = $unknown.$field
                $unknownTarget = $null -ne $flag -and ($flag -isnot [bool] -or $flag)
            } else { $unknownTarget = $true }
            if ($unknownTarget -or $target -isnot [string] -or [string]::IsNullOrWhiteSpace($target) -or $target -ine $ResourceGroup) {
                "$($item.address): resource group target is missing, unknown or outside $ResourceGroup."
            }
        } elseif ($resource.id -ne $groupId -and "$($resource.id)" -notlike "$groupId/*") {
            "$($item.address): is outside resource group $ResourceGroup."
        }
    }
}
