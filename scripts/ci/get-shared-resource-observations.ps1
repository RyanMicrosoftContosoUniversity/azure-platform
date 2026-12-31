function Get-SharedResourceObservations {
    [CmdletBinding()]
    param([Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Resources, [scriptblock]$ArmGet)
    $failed=[pscustomobject]@{readSucceeded=$false;coverageComplete=$false;resources=@()}
    if (-not $Resources.Count) { return $failed }
    $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $allowedCategories=@('networking','dns','bastion','fabric-law','policies','backend','dependencies')
    foreach($resource in $Resources) {
        if ($resource.id -notmatch '(?i)^/subscriptions/[a-z0-9-]+(?:/[a-z0-9._()~-]+)+$' -or
            $resource.category -cnotin $allowedCategories -or $resource.apiVersion -cnotmatch '^\d{4}-\d{2}-\d{2}(?:-preview)?$' -or
            -not $seen.Add([string]$resource.id)) { return $failed }
    }
    if (-not $ArmGet) {
        try { $token=& az account get-access-token --resource 'https://management.azure.com/' --query accessToken -o tsv --only-show-errors }
        catch { return $failed }
        if ($LASTEXITCODE -ne 0 -or -not $token) { return $failed }
        $headers=@{Authorization="Bearer $token"}
        $ArmGet={param($uri) (Invoke-WebRequest -Method Get -Uri $uri -Headers $headers -ErrorAction Stop).Content}
    }
    function Convert-CanonicalElement($element) {
        switch ($element.ValueKind.ToString()) {
            'Object' {
                $map=[System.Collections.Generic.SortedDictionary[string,object]]::new([StringComparer]::Ordinal)
                foreach($property in $element.EnumerateObject()) {
                    if ($map.ContainsKey($property.Name)) { throw 'Duplicate JSON property.' }
                    $map.Add($property.Name,$property.Value)
                }
                $parts=[System.Collections.Generic.List[string]]::new()
                foreach($entry in $map.GetEnumerator()) {
                    $key=ConvertTo-Json -InputObject ([string]$entry.Key) -Compress
                    $parts.Add($key + ':' + (Convert-CanonicalElement $entry.Value))
                }
                return '{' + ($parts -join ',') + '}'
            }
            'Array' {
                $parts=[System.Collections.Generic.List[string]]::new()
                foreach($child in $element.EnumerateArray()) { $parts.Add((Convert-CanonicalElement $child)) }
                return '[' + ($parts -join ',') + ']'
            }
            'String' { return (ConvertTo-Json -InputObject $element.GetString() -Compress) }
            'Number' { return $element.GetRawText() }
            'True' { return 'true' }
            'False' { return 'false' }
            'Null' { return 'null' }
            default { throw 'Unsupported JSON value.' }
        }
    }
    $observed=[System.Collections.Generic.List[object]]::new()
    try {
        foreach($resource in $Resources) {
            $uri='https://management.azure.com' + [string]$resource.id + '?api-version=' + [string]$resource.apiVersion
            $content=& $ArmGet $uri
            if ($content -isnot [string] -or $content.Length -gt 10MB) { throw 'Unreadable resource.' }
            $document=[System.Text.Json.JsonDocument]::Parse($content)
            try {
                $element=$document.RootElement
                if ($element.ValueKind.ToString() -ne 'Object') { throw 'Invalid response.' }
                $responseId=$element.GetProperty('id').GetString()
                if ($responseId.TrimEnd('/') -ine ([string]$resource.id).TrimEnd('/')) { throw 'Resource identity mismatch.' }
                $canonical=Convert-CanonicalElement $element
                $hash=[System.Security.Cryptography.SHA256]::Create()
                try { $digest=[Convert]::ToHexString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($canonical))).ToLowerInvariant() }
                finally { $hash.Dispose() }
                $observed.Add([pscustomobject]@{id=[string]$resource.id;category=[string]$resource.category;apiVersion=[string]$resource.apiVersion;digest=$digest})
            } finally { $document.Dispose() }
        }
    } catch { return $failed }
    [pscustomobject]@{readSucceeded=$true;coverageComplete=$false;resources=@($observed.ToArray())}
}
