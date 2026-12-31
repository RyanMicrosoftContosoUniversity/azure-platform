function Test-SharedInfrastructure {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Baseline, [Parameter(Mandatory)]$Current, [Parameter(Mandatory)][string]$ExpectedSubscription)
    $denied = [pscustomobject]@{ allowed = $false }
    if ($ExpectedSubscription -notmatch '^[A-Za-z0-9-]+$') { return $denied }
    $accountId="/subscriptions/$ExpectedSubscription/resourceGroups/terraform-foundation-rg/providers/Microsoft.Storage/storageAccounts/terraformsaeheus2"
    $containerId="$accountId/blobServices/default/containers/tf-state-container"
    $required = @('networking','dns','bastion','fabric-law','policies','backend','dependencies')
    foreach ($snapshot in @($Baseline,$Current)) {
        if ($snapshot.complete -isnot [bool] -or -not $snapshot.complete -or $snapshot.categories -isnot [array] -or $snapshot.resources -isnot [array]) { return $denied }
        $categories=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        foreach($category in $snapshot.categories) {
            if ($category -isnot [string] -or $category -cnotin $required -or -not $categories.Add($category)) { return $denied }
        }
        if ($categories.Count -ne $required.Count) { return $denied }
    }
    $expected=[System.Collections.Generic.Dictionary[string,object]]::new([StringComparer]::OrdinalIgnoreCase)
    $hasLaw=$false; $hasAccount=$false; $hasContainer=$false
    foreach($resource in $Baseline.resources) {
        $id=([string]$resource.id).TrimEnd('/')
        if ($id -notmatch '(?i)^/subscriptions/[^/]+/[^?#]+$' -or $resource.category -cnotin $required -or $resource.apiVersion -cnotmatch '^\d{4}-\d{2}-\d{2}(?:-preview)?$' -or $resource.digest -cnotmatch '^[a-f0-9]{64}$' -or $expected.ContainsKey($id)) { return $denied }
        if ($resource.category -ceq 'fabric-law' -and $id -match ('(?i)^/subscriptions/' + [regex]::Escape($ExpectedSubscription) + '/resourceGroups/[^/]+/providers/Microsoft\.OperationalInsights/workspaces/Fabric-LAW$')) { $hasLaw=$true }
        if ($resource.category -ceq 'backend' -and $id -ieq $accountId) { $hasAccount=$true }
        if ($resource.category -ceq 'backend' -and $id -ieq $containerId) { $hasContainer=$true }
        $expected.Add($id,$resource)
    }
    if (-not $hasLaw -or -not $hasAccount -or -not $hasContainer) { return $denied }
    $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach($resource in $Current.resources) {
        $id=([string]$resource.id).TrimEnd('/')
        if (-not $seen.Add($id) -or -not $expected.ContainsKey($id) -or $resource.category -cne $expected[$id].category -or $resource.apiVersion -cne $expected[$id].apiVersion -or $resource.digest -cne $expected[$id].digest) { return $denied }
    }
    [pscustomobject]@{ allowed = ($seen.Count -eq $expected.Count) }
}
