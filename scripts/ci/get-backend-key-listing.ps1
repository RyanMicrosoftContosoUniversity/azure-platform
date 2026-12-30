function Get-BackendKeyListing {
    [CmdletBinding()]
    param([scriptblock]$StorageGet)
    $failed=[pscustomobject]@{complete=$false;keys=@()}
    if (-not $StorageGet) {
        try { $token=& az account get-access-token --resource 'https://storage.azure.com/' --query accessToken -o tsv --only-show-errors }
        catch { return $failed }
        if ($LASTEXITCODE -ne 0 -or -not $token) { return $failed }
        $headers=@{Authorization="Bearer $token";'x-ms-version'='2023-11-03'}
        $StorageGet={param($uri) (Invoke-WebRequest -Method Get -Uri $uri -Headers $headers -ErrorAction Stop).Content}
    }
    $base='https://terraformsaeheus2.blob.core.windows.net/tf-state-container?restype=container&comp=list&maxresults=5000'
    $keys=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $markers=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $marker=''
    try {
        do {
            $uri=$base
            if ($marker) { $uri+='&marker='+[Uri]::EscapeDataString($marker) }
            $content=& $StorageGet $uri
            if ($content -isnot [string] -or $content.Length -gt 20MB) { throw 'Invalid listing.' }
            $content=$content.TrimStart([char]0xfeff)
            $settings=[Xml.XmlReaderSettings]::new();$settings.DtdProcessing=[Xml.DtdProcessing]::Prohibit;$settings.XmlResolver=$null
            $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($content),$settings)
            try { $xml=[Xml.XmlDocument]::new();$xml.XmlResolver=$null;$xml.Load($reader) } finally { $reader.Dispose() }
            $root=$xml.SelectSingleNode('/EnumerationResults');$blobs=$xml.SelectSingleNode('/EnumerationResults/Blobs');$next=$xml.SelectSingleNode('/EnumerationResults/NextMarker')
            if (-not $root -or -not $blobs -or -not $next -or $root.GetAttribute('ContainerName') -cne 'tf-state-container' -or
                $root.GetAttribute('ServiceEndpoint') -ine 'https://terraformsaeheus2.blob.core.windows.net/' -or $blobs.SelectNodes('BlobPrefix').Count) { throw 'Incomplete listing.' }
            foreach($blob in $blobs.SelectNodes('Blob')) {
                $nameNodes=$blob.SelectNodes('Name')
                if ($nameNodes.Count -ne 1 -or -not $nameNodes[0].InnerText -or -not $keys.Add($nameNodes[0].InnerText)) { throw 'Invalid blob identity.' }
            }
            $marker=[string]$next.InnerText
            if ($marker.Length -gt 4096 -or ($marker -and -not $markers.Add($marker)) -or $markers.Count -gt 10000) { throw 'Invalid continuation.' }
        } while ($marker)
    } catch { return $failed }
    [pscustomobject]@{complete=$true;keys=@($keys)}
}
