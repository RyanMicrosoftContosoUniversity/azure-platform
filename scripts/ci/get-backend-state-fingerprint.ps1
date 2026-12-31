function Get-BackendStateFingerprint {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Key, [scriptblock]$StorageGet)
    $failed=[pscustomobject]@{available=$false;exists=$null;lineage=$null;serial=$null;digest=$null}
    if ($Key -notmatch '^[A-Za-z0-9._/-]+$' -or $Key -match '(^/|/$|//|(^|/)\.\.?(/|$))') { return $failed }
    if (-not $StorageGet) {
        try { $token=& az account get-access-token --resource 'https://storage.azure.com/' --query accessToken -o tsv --only-show-errors }
        catch { return $failed }
        if ($LASTEXITCODE -ne 0 -or -not $token) { return $failed }
        $headers=@{Authorization="Bearer $token";'x-ms-version'='2023-11-03'}
        $StorageGet={
            param($uri)
            $response=Invoke-WebRequest -Method Get -Uri $uri -Headers $headers -SkipHttpErrorCheck -ErrorAction Stop
            @{status=[int]$response.StatusCode;content=$response.Content;errorCode=[string]$response.Headers['x-ms-error-code']}
        }
    }
    $encoded=(($Key -split '/') | ForEach-Object {[Uri]::EscapeDataString($_)}) -join '/'
    $uri="https://terraformsaeheus2.blob.core.windows.net/tf-state-container/$encoded"
    try {
        $response=& $StorageGet $uri
        if ($response.status -eq 404 -and $response.errorCode -ceq 'BlobNotFound') { return [pscustomobject]@{available=$true;stateKey=$Key;exists=$false;lineage=$null;serial=$null;digest=$null} }
        if ($response.status -ne 200 -or $response.content -isnot [string] -or $response.content.Length -gt 100MB) { return $failed }
        $content=[string]$response.content
        $state=$content.TrimStart([char]0xfeff) | ConvertFrom-Json -AsHashtable -Depth 100 -ErrorAction Stop
        $lineage=[guid]::Empty
        if ($state.version -ne 4 -or -not [guid]::TryParse([string]$state.lineage,[ref]$lineage) -or
            ($state.serial -isnot [long] -and $state.serial -isnot [int]) -or $state.serial -lt 0 -or $state.resources -isnot [array]) { return $failed }
        $hash=[System.Security.Cryptography.SHA256]::Create()
        try { $digest=[Convert]::ToHexString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($content))).ToLowerInvariant() }
        finally { $hash.Dispose() }
        [pscustomobject]@{available=$true;stateKey=$Key;exists=$true;lineage=$lineage.ToString();serial=[long]$state.serial;digest=$digest}
    } catch { $failed }
}
