function Get-ResourceGroupContents {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$GroupId, [scriptblock]$ArmGet)
    $incomplete = [pscustomobject]@{ listingComplete = $false; coverageComplete = $false; resourceIds = @() }
    $group = $GroupId.TrimEnd('/')
    if ($group -notmatch '(?i)^/subscriptions/[a-z0-9-]+/resourceGroups/[a-z0-9._()~-]+$') { return $incomplete }
    $path = $group + '/resources'
    if (-not $ArmGet) {
        try { $token = & az account get-access-token --resource 'https://management.azure.com/' --query accessToken --output tsv --only-show-errors }
        catch { return $incomplete }
        if ($LASTEXITCODE -ne 0 -or -not $token) { return $incomplete }
        $headers = @{ Authorization = "Bearer $token" }
        $ArmGet = { param($uri) Invoke-RestMethod -Method Get -Uri $uri -Headers $headers -ErrorAction Stop }
    }
    $uri = 'https://management.azure.com' + $path + '?api-version=2021-04-01'
    $seenPages = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $resources = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    try {
        while ($uri) {
            $parsed = [Uri]$uri
            if (-not $parsed.IsAbsoluteUri -or $parsed.Scheme -cne 'https' -or $parsed.Host -ine 'management.azure.com' -or
                -not $parsed.IsDefaultPort -or $parsed.UserInfo -or $parsed.Fragment -or
                [Uri]::UnescapeDataString($parsed.AbsolutePath) -ine $path -or -not $seenPages.Add($parsed.AbsoluteUri)) { throw 'Invalid continuation.' }
            $page = & $ArmGet $parsed.AbsoluteUri
            if ($null -eq $page -or $page.value -isnot [array]) { throw 'Incomplete response.' }
            foreach ($item in $page.value) {
                $id = [string]$item.id
                $resourcePattern = '(?i)^' + [regex]::Escape($group) + '/providers/[^/?#\\]+/[^/?#\\]+/[^/?#\\]+(?:/[^/?#\\]+)*$'
                if ($id -notmatch $resourcePattern -or -not $resources.Add($id)) { throw 'Invalid resource identity.' }
            }
            $uri = [string]$page.nextLink
            if ($seenPages.Count -gt 10000) { throw 'Pagination limit reached.' }
        }
    } catch { return $incomplete }
    [pscustomobject]@{ listingComplete = $true; coverageComplete = $false; resourceIds = @($resources) }
}
