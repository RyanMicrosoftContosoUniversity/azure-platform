function Test-UnrelatedBackendBlobs {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Baseline,[Parameter(Mandatory)]$Current,[Parameter(Mandatory)][string]$TargetKey)
    $denied=[pscustomobject]@{allowed=$false}
    if($TargetKey -notmatch '^[A-Za-z0-9._/-]+$' -or $TargetKey -match '(^/|/$|//|(^|/)\.\.?(/|$))'){return $denied}
    $maps=@()
    foreach($snapshot in @($Baseline,$Current)){
        if($snapshot.complete -isnot [bool] -or -not $snapshot.complete -or $snapshot.targetKey -cne $TargetKey -or $snapshot.blobs -isnot [array]){return $denied}
        $map=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
        foreach($blob in $snapshot.blobs){
            if($blob.name -isnot [string] -or -not $blob.name -or $blob.name -ceq $TargetKey -or $blob.etag -isnot [string] -or -not $blob.etag -or ($blob.length -isnot [long] -and $blob.length -isnot [int]) -or $blob.length -lt 0 -or $map.ContainsKey($blob.name)){return $denied}
            $map.Add($blob.name,$blob)
        }
        $maps+=,$map
    }
    if($maps[0].Count -ne $maps[1].Count){return $denied}
    foreach($name in $maps[0].Keys){if(-not $maps[1].ContainsKey($name) -or $maps[0][$name].etag -cne $maps[1][$name].etag -or $maps[0][$name].length -ne $maps[1][$name].length){return $denied}}
    [pscustomobject]@{allowed=$true}
}

function Get-UnrelatedBackendBlobs {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$TargetKey,[scriptblock]$StorageGet)
    $failed=[pscustomobject]@{complete=$false}
    if($TargetKey -notmatch '^[A-Za-z0-9._/-]+$' -or $TargetKey -match '(^/|/$|//|(^|/)\.\.?(/|$))'){return $failed}
    if(-not $StorageGet){
        try {$token=& az account get-access-token --resource 'https://storage.azure.com/' --query accessToken -o tsv --only-show-errors} catch {return $failed}
        if($LASTEXITCODE -ne 0 -or -not $token){return $failed}
        $headers=@{Authorization="Bearer $token";'x-ms-version'='2023-11-03'}
        $StorageGet={param($uri) (Invoke-WebRequest -Method Get -Uri $uri -Headers $headers -ErrorAction Stop).Content}
    }
    $base='https://terraformsaeheus2.blob.core.windows.net/tf-state-container?restype=container&comp=list&maxresults=5000'
    $snapshots=@()
    try {
        foreach($pass in 1..2){
            $names=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
            $markers=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
            $blobs=[Collections.Generic.List[object]]::new();$marker=''
            do {
                $uri=$base;if($marker){$uri+='&marker='+[Uri]::EscapeDataString($marker)}
                $content=& $StorageGet $uri
                if($content -isnot [string] -or $content.Length -gt 20MB){throw 'Invalid listing.'}
                $settings=[Xml.XmlReaderSettings]::new();$settings.DtdProcessing=[Xml.DtdProcessing]::Prohibit;$settings.XmlResolver=$null
                $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($content.TrimStart([char]0xfeff)),$settings)
                try {$xml=[Xml.XmlDocument]::new();$xml.XmlResolver=$null;$xml.Load($reader)} finally {$reader.Dispose()}
                $roots=$xml.SelectNodes('/EnumerationResults');$itemNodes=$xml.SelectNodes('/EnumerationResults/Blobs');$nextNodes=$xml.SelectNodes('/EnumerationResults/NextMarker')
                if($roots.Count -ne 1 -or $itemNodes.Count -ne 1 -or $nextNodes.Count -ne 1){throw 'Incomplete listing.'}
                $root=$roots[0];$items=$itemNodes[0];$next=$nextNodes[0]
                if($root.GetAttribute('ContainerName') -cne 'tf-state-container' -or $root.GetAttribute('ServiceEndpoint') -ine 'https://terraformsaeheus2.blob.core.windows.net/' -or $items.SelectNodes('BlobPrefix').Count){throw 'Incomplete listing.'}
                foreach($item in $items.SelectNodes('Blob')){
                    $name=$item.SelectNodes('Name');$etag=$item.SelectNodes('Properties/Etag');$size=$item.SelectNodes('Properties/Content-Length');$length=0L
                    if($name.Count -ne 1 -or -not $name[0].InnerText -or -not $names.Add($name[0].InnerText) -or $etag.Count -ne 1 -or -not $etag[0].InnerText -or $size.Count -ne 1 -or -not [long]::TryParse($size[0].InnerText,[ref]$length) -or $length -lt 0){throw 'Invalid blob metadata.'}
                    if($name[0].InnerText -cne $TargetKey){$blobs.Add([pscustomobject]@{name=$name[0].InnerText;etag=$etag[0].InnerText;length=$length})}
                }
                $marker=[string]$next.InnerText
                if($marker.Length -gt 4096 -or ($marker -and -not $markers.Add($marker)) -or $markers.Count -gt 10000){throw 'Invalid continuation.'}
            } while($marker)
            $snapshots+=,[pscustomobject]@{complete=$true;targetKey=$TargetKey;blobs=@($blobs.ToArray())}
        }
        if(-not (Test-UnrelatedBackendBlobs -Baseline $snapshots[0] -Current $snapshots[1] -TargetKey $TargetKey).allowed){return $failed}
        $snapshots[1]
    } catch { $failed }
}
