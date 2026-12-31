function Test-DashboardScopeManifest {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Manifest, [Parameter(Mandatory)][string]$Environment, [Parameter(Mandatory)][string]$Reviewer)
    $denied=[pscustomobject]@{allowed=$false}
    try {
        $subscription=[guid]::Empty
        if(-not [guid]::TryParse([string]$Manifest.subscriptionId,[ref]$subscription) -or
            $Manifest.stateKey -cne 'resource-groups/dashboards.tfstate' -or $Manifest.environment -cne $Environment -or
            [string]::IsNullOrWhiteSpace($Reviewer) -or $Manifest.ownerReviewer -ine $Reviewer -or
            [string]::IsNullOrWhiteSpace([string]$Manifest.inputIdentity) -or $Manifest.inputDigest -cnotmatch '^[a-f0-9]{64}$' -or
            $Manifest.externalDataFactoryId -notmatch '(?i)^/subscriptions/[0-9a-f-]{36}/resourcegroups/[^/]+/providers/microsoft[.]datafactory/factories/[^/]+$' -or
            $Manifest.scopeComplete -isnot [bool] -or -not $Manifest.scopeComplete -or
            $Manifest.ownershipReviewComplete -isnot [bool] -or -not $Manifest.ownershipReviewComplete -or
            $Manifest.dependenciesComplete -isnot [bool] -or -not $Manifest.dependenciesComplete -or $Manifest.resourceIds -isnot [array]){return $denied}
        $group="/subscriptions/$($subscription.ToString())/resourceGroups/dashboards"
        $expected=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        [void]$expected.Add($group);[void]$expected.Add("$group/providers/Microsoft.Portal/dashboards/7618d74a-144e-4c58-a008-468223e78176")
        if($Manifest.resourceIds.Count -ne 2){return $denied}
        foreach($id in $Manifest.resourceIds){if($id -isnot [string] -or -not $expected.Remove($id.TrimEnd('/'))){return $denied}}
        if($expected.Count){return $denied}
        $hashes=@{}
        foreach($property in $Manifest.sourceHashes.PSObject.Properties){$hashes[$property.Name]=[string]$property.Value}
        $files=@('main.tf','variables.tf','versions.tf','imports.tf','.terraform.lock.hcl','dashboard-properties.json')
        if($hashes.Count -ne $files.Count){return $denied}
        foreach($name in $files){if(-not $hashes.ContainsKey($name) -or $hashes[$name] -cnotmatch '^[a-f0-9]{64}$'){return $denied}}
        [pscustomobject]@{allowed=$true;subscription=$subscription.ToString();group=$group;dashboard="$group/providers/Microsoft.Portal/dashboards/7618d74a-144e-4c58-a008-468223e78176";sourceHashes=$hashes}
    } catch { $denied }
}
