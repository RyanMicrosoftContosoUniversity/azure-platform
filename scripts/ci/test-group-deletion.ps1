function Test-GroupDeletion {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$GroupId,
        [Parameter(Mandatory)][AllowEmptyCollection()][string[]]$ListedResources,
        [Parameter(Mandatory)][AllowEmptyCollection()][string[]]$ApprovedResourceIds,
        [object[]]$BlockingDependencies = @(),
        [switch]$DependenciesComplete,
        [switch]$InventoryComplete
    )
    $denied = [pscustomobject]@{ allowed = $false }
    $group = $GroupId.TrimEnd('/')
    if (-not $InventoryComplete -or -not $DependenciesComplete -or $BlockingDependencies.Count -or $group -notmatch '(?i)^/subscriptions/[^/]+/resourcegroups/[^/]+$' -or $group -match '(?i)/resourcegroups/(terraform-rg|terraform-foundation-rg)$') { return $denied }
    $approved = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($id in $ApprovedResourceIds) {
        if (-not $id.StartsWith($group + '/', [StringComparison]::OrdinalIgnoreCase)) { return $denied }
        [void]$approved.Add($id.TrimEnd('/'))
    }
    foreach ($id in $ListedResources) {
        if (-not $id.StartsWith($group + '/', [StringComparison]::OrdinalIgnoreCase) -or -not $approved.Contains($id.TrimEnd('/'))) { return $denied }
    }
    [pscustomobject]@{ allowed = $true }
}
