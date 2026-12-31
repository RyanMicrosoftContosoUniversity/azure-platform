function Get-ReviewedDashboardSourceHashes {
    @{
        'main.tf'='0a52939537025cc4f475a2cc7a4daed95d43a078e0ae73f57221b29fa862cdc6'
        'variables.tf'='97f0c826be900b9c4e51f8f78577370c93e7e3b8ca60c96330ffb83ed275fd24'
        'versions.tf'='d52d699768160b9b952233491ba65c4883047c694ebe0a1a84398ab8c4ead684'
        'imports.tf'='4547423ce5202ba8fe95d7c2f4d940bc01a3a3df9707b37767600c1dd09a6ffc'
        '.terraform.lock.hcl'='1ac961a5a1d34f6d4dd02c5fb077599b69d536013fef6ec2761b598aeaf5d5a3'
    }
}

function Test-ReviewedDashboardSource {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Root, [hashtable]$ExpectedHashes)
    $denied=[pscustomobject]@{allowed=$false}
    try {
        $directory=Get-Item -LiteralPath $Root -ErrorAction Stop
        if(-not $directory.PSIsContainer){return $denied}
        for($item=$directory;$item;$item=$item.Parent){if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){return $denied}}
        if ($PSBoundParameters.ContainsKey('ExpectedHashes')) {
            $required=@('main.tf','variables.tf','versions.tf','imports.tf','.terraform.lock.hcl','dashboard-properties.json')
            if ($null -eq $ExpectedHashes -or $ExpectedHashes.Count -ne $required.Count) {return $denied}
            foreach ($name in $required) {
                if (-not $ExpectedHashes.ContainsKey($name) -or $ExpectedHashes[$name] -cnotmatch '^[a-f0-9]{64}$') {return $denied}
            }
            $expected=$ExpectedHashes
        } else { $expected=Get-ReviewedDashboardSourceHashes }
        $files=@(Get-ChildItem -LiteralPath $directory.FullName -Force -ErrorAction Stop)
        if($files.Count -ne $expected.Count){return $denied}
        $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        foreach($file in $files){
            if($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
                -not $expected.ContainsKey($file.Name) -or -not $seen.Add($file.Name) -or
                (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant() -cne $expected[$file.Name]){return $denied}
        }
        [pscustomobject]@{allowed=($seen.Count -eq $expected.Count)}
    } catch { $denied }
}
