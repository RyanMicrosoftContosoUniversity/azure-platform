function Test-FoundationStateOwnership {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string[]]$ResourceIds,
        [Parameter(Mandatory)][object[]]$Locations,
        [Parameter(Mandatory)][string]$ProposedKey,
        [switch]$LocationsComplete,
        [scriptblock]$ListBlobs,
        [scriptblock]$ReadBlob,
        [scriptblock]$GetStorageToken
    )

    $issues = [System.Collections.Generic.List[object]]::new()
    if (-not $LocationsComplete -or -not $Locations.Count) { $issues.Add([pscustomobject]@{ code = 'unknown-locations' }) }
    if (-not $ProposedKey -or -not $ResourceIds.Count) { $issues.Add([pscustomobject]@{ code = 'invalid-input' }) }
    $targets = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($id in $ResourceIds) {
        if ($id -notmatch '(?i)^/(subscriptions|providers)/[^/]+(?:/[^/]+)+/?$') { $issues.Add([pscustomobject]@{ code = 'invalid-resource-id' }); continue }
        [void]$targets.Add($id.TrimEnd('/'))
    }
    $backendFound = $false
    foreach ($location in $Locations) {
        if ($location.account -ieq 'terraformsaeheus2' -and $location.container -ieq 'tf-state-container') { $backendFound = $true }
        if ($location.account -notmatch '^[a-z0-9]{3,24}$' -or $location.container -notmatch '^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$') { $issues.Add([pscustomobject]@{ code = 'invalid-location' }) }
    }
    if (-not $backendFound) { $issues.Add([pscustomobject]@{ code = 'backend-not-listed' }) }
    if ($issues.Count) { return [pscustomobject]@{ eligible = $false; issues = @($issues.ToArray()) } }

    if (-not $ListBlobs -or -not $ReadBlob) {
        if (-not $GetStorageToken) {
            $GetStorageToken = {
                $value = & az account get-access-token --resource 'https://storage.azure.com/' --query accessToken --output tsv --only-show-errors
                if ($LASTEXITCODE -ne 0) { throw 'Storage authentication unavailable.' }
                $value
            }
        }
        try { $token = & $GetStorageToken } catch { $token = $null }
        if (-not $token) { return [pscustomobject]@{ eligible = $false; issues = @([pscustomobject]@{ code = 'authentication-unavailable' }) } }
        $headers = @{ Authorization = "Bearer $token"; 'x-ms-version' = '2023-11-03' }
    }
    if (-not $ListBlobs) {
        $ListBlobs = {
            param($location)
            $names = [System.Collections.Generic.List[string]]::new()
            $directories = [System.Collections.Generic.List[string]]::new()
            $marker = ''
            $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
            $seenNames = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
            do {
                $url = "https://$($location.account).blob.core.windows.net/$($location.container)?restype=container&comp=list&maxresults=5000"
                if ($marker) { $url += '&marker=' + [uri]::EscapeDataString($marker) }
                $response = Invoke-WebRequest -Method Get -Uri $url -Headers $headers -ErrorAction Stop
                if ($response.Content -isnot [string] -or $response.Content.Length -gt 20MB) { throw 'Invalid blob listing.' }
                $settings=[Xml.XmlReaderSettings]::new(); $settings.DtdProcessing=[Xml.DtdProcessing]::Prohibit; $settings.XmlResolver=$null
                $reader=[Xml.XmlReader]::Create([IO.StringReader]::new(([string]$response.Content).TrimStart([char]0xfeff)), $settings)
                try { $xml=[Xml.XmlDocument]::new(); $xml.XmlResolver=$null; $xml.Load($reader) } finally { $reader.Dispose() }
                $root=$xml.SelectSingleNode('/EnumerationResults'); $blobNodes=$xml.SelectNodes('/EnumerationResults/Blobs'); $nextNodes=$xml.SelectNodes('/EnumerationResults/NextMarker')
                if (-not $root -or $blobNodes.Count -ne 1 -or $nextNodes.Count -ne 1 -or
                    $root.GetAttribute('ServiceEndpoint') -ine "https://$($location.account).blob.core.windows.net/" -or
                    $root.GetAttribute('ContainerName') -cne $location.container) { throw 'Invalid blob listing.' }
                $blobNode=$blobNodes[0]; $next=$nextNodes[0]
                if ($blobNode.SelectNodes('*[not(self::Blob)]').Count) { throw 'Invalid blob listing.' }
                foreach ($blob in $blobNode.SelectNodes('Blob')) {
                    $nameNodes=$blob.SelectNodes('Name'); $types=$blob.SelectNodes('Properties/ResourceType')
                    if ($nameNodes.Count -ne 1 -or -not $nameNodes[0].InnerText -or $types.Count -gt 1) { throw 'Invalid blob listing entry.' }
                    $name=$nameNodes[0].InnerText
                    if (-not $seenNames.Add($name)) { throw 'Duplicate blob listing entry.' }
                    if ($types.Count -eq 1 -and $types[0].InnerText -eq 'directory') { $directories.Add($name); continue }
                    if ($types.Count -eq 1 -and $types[0].InnerText -ne 'file') { throw 'Unknown blob type.' }
                    $names.Add($name)
                }
                $marker = [string]$next.InnerText
                if ($marker.Length -gt 4096 -or ($marker -and -not $seen.Add($marker)) -or $seen.Count -gt 10000) { throw 'Invalid blob continuation marker.' }
            } while ($marker)
            return @{ complete = $true; names = @($names.ToArray()); directories = @($directories.ToArray()) }
        }
    }
    if (-not $ReadBlob) {
        $ReadBlob = {
            param($location, $blob)
            $escaped = (($blob -split '/') | ForEach-Object { [uri]::EscapeDataString($_) }) -join '/'
            $url = "https://$($location.account).blob.core.windows.net/$($location.container)/$escaped"
            (Invoke-WebRequest -Method Get -Uri $url -Headers $headers -ErrorAction Stop).Content
        }
    }

    foreach ($location in $Locations) {
        try {
            $listing = & $ListBlobs $location
            if ($null -eq $listing -or $listing.complete -ne $true -or $null -eq $listing.names) { throw 'Listing unavailable.' }
            $blobs = @($listing.names)
            if ($null -ne $listing.directories) {
                foreach ($directory in $listing.directories) {
                    if ($directory -isnot [string] -or -not $directory) { throw 'Invalid directory marker.' }
                    if ($location.account -ieq 'terraformsaeheus2' -and $location.container -ieq 'tf-state-container' -and $directory -ceq $ProposedKey) {
                        $issues.Add([pscustomobject]@{ code = 'key-collision' })
                    }
                }
            }
        } catch { $issues.Add([pscustomobject]@{ code = 'listing-unavailable' }); continue }
        foreach ($blob in $blobs) {
            if ($blob -isnot [string] -or -not $blob) { $issues.Add([pscustomobject]@{ code = 'listing-incomplete' }); continue }
            if ($location.account -ieq 'terraformsaeheus2' -and $location.container -ieq 'tf-state-container' -and $blob -ceq $ProposedKey) {
                $issues.Add([pscustomobject]@{ code = 'key-collision' })
            }
            try {
                $contents = & $ReadBlob $location $blob
                $state = ([string]$contents).TrimStart([char]0xfeff) | ConvertFrom-Json -AsHashtable -Depth 100 -ErrorAction Stop
                if ($state.version -ne 4 -or -not $state.ContainsKey('resources') -or $null -eq $state.resources) { throw 'Unsupported or incomplete state.' }
                foreach ($resource in $state.resources) {
                    if ($resource.mode -eq 'data') { continue }
                    if ($resource.mode -ne 'managed' -or $null -eq $resource.instances) { throw 'Unrecognized resource.' }
                    foreach ($instance in $resource.instances) {
                        $id = [string]$instance.attributes.id
                        if ($id -notmatch '(?i)^/(subscriptions|providers)/[^/]+(?:/[^/]+)+/?$') { throw 'An instance identity could not be established.' }
                        if ($targets.Contains($id.TrimEnd('/'))) { $issues.Add([pscustomobject]@{ code = 'already-owned' }) }
                    }
                }
            } catch { $issues.Add([pscustomobject]@{ code = 'unreadable-or-unsupported-state' }) }
        }
    }
    [pscustomobject]@{ eligible = ($issues.Count -eq 0); issues = @($issues.ToArray()) }
}
