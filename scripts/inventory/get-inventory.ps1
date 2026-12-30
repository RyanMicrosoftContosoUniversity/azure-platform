function Get-FoundationInventory {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9-]+$')][string]$SubscriptionId,
        [Parameter(Mandatory)][string]$OutputPath,
        [scriptblock]$GraphQuery,
        [scriptblock]$ArmGet
    )

    $repo = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..')).TrimEnd('\', '/')
    $output = [System.IO.Path]::GetFullPath($OutputPath)
    if ($output.StartsWith($repo + [System.IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Inventory output must be outside the repository.'
    }
    $parent = Get-Item -LiteralPath ([System.IO.Path]::GetDirectoryName($output)) -ErrorAction Stop
    for ($dir = $parent; $dir; $dir = $dir.Parent) {
        if ($dir.Attributes -band [System.IO.FileAttributes]::ReparsePoint) { throw 'Output path must not traverse a symbolic link.' }
    }
    if (Test-Path -LiteralPath $output) { throw 'Inventory output already exists; choose a new private path.' }

    if (-not $GraphQuery -or -not $ArmGet) {
        $token = & az account get-access-token --resource 'https://management.azure.com/' --query accessToken --output tsv --only-show-errors
        if ($LASTEXITCODE -eq 0 -and $token) { $headers = @{ Authorization = "Bearer $token" } }
        else { $headers = $null }
    }
    if (-not $GraphQuery) {
        $GraphQuery = {
            param($subscription, $token)
            if (-not $headers) { throw 'Management authentication unavailable.' }
            $options = @{ '$top' = 1000; resultFormat = 'objectArray' }
            if ($token) { $options['$skipToken'] = $token }
            $body = @{ subscriptions = @($subscription); query = 'Resources | project id, name, type, resourceGroup, location, subscriptionId, managedBy, properties'; options = $options } | ConvertTo-Json -Depth 10 -Compress
            Invoke-RestMethod -Method Post -Uri 'https://management.azure.com/providers/Microsoft.ResourceGraph/resources?api-version=2024-04-01' -Headers $headers -ContentType 'application/json' -Body $body -ErrorAction Stop
        }
    }
    if (-not $ArmGet) {
        $ArmGet = {
            param($uri)
            if (-not $headers) { throw 'Management authentication unavailable.' }
            if ($uri.StartsWith('/')) { $uri = 'https://management.azure.com' + $uri }
            Invoke-RestMethod -Method Get -Uri $uri -Headers $headers -ErrorAction Stop
        }
    }

    $resources = [System.Collections.Generic.List[object]]::new()
    $coverage = [System.Collections.Generic.List[object]]::new()
    $scope = "/subscriptions/$SubscriptionId"
    try {
        $token = $null
        $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        do {
            $page = & $GraphQuery $SubscriptionId $token
            if ($null -eq $page -or $null -eq $page.data) { throw 'Resource Graph returned an incomplete page.' }
            foreach ($item in $page.data) {
                if (-not $item.id -or -not ([string]$item.id).StartsWith($scope + '/', [StringComparison]::OrdinalIgnoreCase)) { throw 'Resource Graph returned an out-of-scope record.' }
                $resources.Add($item)
            }
            $token = if ($page.skipToken) { [string]$page.skipToken } elseif ($page.skip_token) { [string]$page.skip_token } elseif ($page.'$skipToken') { [string]$page.'$skipToken' } else { $null }
            if (-not $token -and [string]$page.resultTruncated -eq 'true') { throw 'Resource Graph omitted the continuation token.' }
            if ($token -and -not $seen.Add($token)) { throw 'Resource Graph repeated a continuation token.' }
        } while ($token)
        $coverage.Add([pscustomobject]@{ source = 'resources'; status = 'complete' })
    } catch {
        $resources.Clear()
        $coverage.Add([pscustomobject]@{ source = 'resources'; status = 'incomplete'; reason = 'Discovery failed or returned invalid or out-of-scope data.' })
    }

    $collections = @{}
    $sources = [ordered]@{
        resourceGroups = "$scope/resourcegroups?api-version=2021-04-01"
        roleAssignments = "$scope/providers/Microsoft.Authorization/roleAssignments?api-version=2022-04-01"
        policyAssignments = "$scope/providers/Microsoft.Authorization/policyAssignments?api-version=2023-04-01"
        policyDefinitions = "$scope/providers/Microsoft.Authorization/policyDefinitions?api-version=2023-04-01"
        policySetDefinitions = "$scope/providers/Microsoft.Authorization/policySetDefinitions?api-version=2023-04-01"
        locks = "$scope/providers/Microsoft.Authorization/locks?api-version=2016-09-01"
    }
    foreach ($source in $sources.Keys) {
        $items = [System.Collections.Generic.List[object]]::new()
        try {
            $uri = $sources[$source]
            $excluded = $false
            $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
            do {
                if ($uri -match '^https://') {
                    $parsed = [Uri]$uri
                    if ($parsed.Host -ne 'management.azure.com') { throw 'Untrusted pagination host.' }
                    $requestPath = $parsed.AbsolutePath
                } else { $requestPath = ($uri -split '\?', 2)[0] }
                if (-not ($requestPath.Equals($scope, [StringComparison]::OrdinalIgnoreCase) -or $requestPath.StartsWith($scope + '/', [StringComparison]::OrdinalIgnoreCase))) { throw 'Out-of-scope pagination.' }
                if (-not $seen.Add($uri)) { throw 'Repeated ARM continuation link.' }
                $page = & $ArmGet $uri
                if ($null -eq $page -or $null -eq $page.value) { throw 'ARM returned an incomplete page.' }
                foreach ($item in $page.value) {
                    if (-not $item.id) { throw 'ARM record is missing its identity.' }
                    if (-not (([string]$item.id).StartsWith($scope + '/', [StringComparison]::OrdinalIgnoreCase))) {
                        if ($source -in @('roleAssignments', 'policyAssignments', 'policyDefinitions', 'policySetDefinitions')) { $excluded = $true; continue }
                        throw 'Out-of-scope ARM record.'
                    }
                    $items.Add($item)
                }
                $uri = [string]$page.nextLink
            } while ($uri)
            if ($excluded) { $coverage.Add([pscustomobject]@{ source = $source; status = 'incomplete'; reason = 'Out-of-subscription inherited or built-in controls were excluded and require separate review.' }) }
            else { $coverage.Add([pscustomobject]@{ source = $source; status = 'complete' }) }
        } catch {
            $items.Clear()
            $coverage.Add([pscustomobject]@{ source = $source; status = 'incomplete'; reason = 'Discovery failed or returned invalid or out-of-scope data.' })
        }
        $collections[$source] = @($items.ToArray())
    }
    $coverage.Add([pscustomobject]@{ source = 'providerChildrenAndInheritedControls'; status = 'incomplete'; reason = 'Provider-specific child and data-plane resources, management-group controls and cross-subscription dependencies require separate review.' })
    $records = [ordered]@{}
    $allSources = [ordered]@{ resources = @($resources.ToArray()) }
    foreach ($source in $sources.Keys) { $allSources[$source] = $collections[$source] }
    foreach ($source in $allSources.Keys) {
        foreach ($item in $allSources[$source]) {
            $id = ([string]$item.id).TrimEnd('/')
            $key = $id.ToLowerInvariant()
            if ($records.Contains($key)) { continue }
            $recordScope = $scope
            if ($id -match '(?i)^(/subscriptions/[^/]+/resourceGroups/[^/]+)') { $recordScope = $Matches[1] }
            $records[$key] = [pscustomobject]@{
                id = $id; type = $item.type; subscription = $SubscriptionId; scope = $recordScope
                location = $item.location; name = $item.name; classification = 'pending'
                reason = 'Ownership and lifecycle have not been verified.'; source = $source
            }
        }
    }
    $result = [ordered]@{ subscriptionId = $SubscriptionId; collectedAtUtc = [DateTime]::UtcNow.ToString('o'); resources = @($resources.ToArray()); inventoryRecords = @($records.Values); coverage = @($coverage.ToArray()) }
    foreach ($source in $sources.Keys) { $result[$source] = $collections[$source] }
    $json = $result | ConvertTo-Json -Depth 100
    $stream = [System.IO.File]::Open($output, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
    try { $writer = [System.IO.StreamWriter]::new($stream, [System.Text.UTF8Encoding]::new($false)); $writer.Write($json); $writer.Flush() } finally { $stream.Dispose() }
    [pscustomobject]$result
}
