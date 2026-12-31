. (Join-Path $PSScriptRoot 'test-reviewed-dashboard-source.ps1')

function Export-ReviewedDashboardRoot {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Repository, [Parameter(Mandatory)][string]$Commit,
          [Parameter(Mandatory)][string]$Destination, [string]$Token, [scriptblock]$GetJson)
    if ($Repository -cne 'RyanMicrosoftContosoUniversity/azure-platform' -or $Commit -cnotmatch '^[a-f0-9]{40}$') { throw 'Invalid reviewed source identity.' }
    $repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..')).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
    $destinationPath=[IO.Path]::GetFullPath($Destination)
    if ($destinationPath.StartsWith($repo,[StringComparison]::OrdinalIgnoreCase) -or (Test-Path -LiteralPath $destinationPath)) { throw 'Source export requires a new private destination.' }
    for($item=Get-Item -LiteralPath ([IO.Path]::GetDirectoryName($destinationPath)) -ErrorAction Stop;$item;$item=$item.Parent) {
        if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Source export must not use a symbolic link.'}
    }
    if(-not $GetJson){
        if(-not $Token){throw 'Authenticated source access is required.'}
        $headers=@{Authorization="Bearer $Token";Accept='application/vnd.github+json';'X-GitHub-Api-Version'='2022-11-28';'User-Agent'='terraform-foundation-source'}
        $GetJson={param($uri) Invoke-RestMethod -Method Get -Uri $uri -Headers $headers -MaximumRedirection 0 -ErrorAction Stop}
    }
    $expected=Get-ReviewedDashboardSourceHashes
    $created=$false;$success=$false
    try {
        $base="https://api.github.com/repos/$Repository"
        $commitData=& $GetJson "$base/git/commits/$Commit"
        $treeId=[string]$commitData.tree.sha
        if($commitData.sha -cne $Commit -or $treeId -cnotmatch '^[a-f0-9]{40}$'){throw 'Invalid commit response.'}
        $tree=& $GetJson "$base/git/trees/$($treeId)?recursive=1"
        if($tree.sha -cne $treeId -or $tree.truncated -isnot [bool] -or $tree.truncated -or $tree.tree -isnot [array]){throw 'Incomplete source tree.'}
        $prefix='stacks/resource-groups/dashboards/'
        $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        foreach($entry in $tree.tree){
            $path=[string]$entry.path
            if(-not $path.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)){continue}
            if(-not $path.StartsWith($prefix,[StringComparison]::Ordinal) -or $entry.mode -ceq '120000'){throw 'Unsafe source tree.'}
            $relative=$path.Substring($prefix.Length)
            if($relative -match '(?i)(\.tf|\.tf\.json|\.tfvars|\.tfvars\.json|\.terraform\.lock\.hcl)$'){
                if(-not $expected.ContainsKey($relative) -or $entry.type -cne 'blob' -or $entry.mode -cne '100644' -or -not $seen.Add($relative)){throw 'Unexpected configuration source.'}
            }
        }
        if($seen.Count -ne $expected.Count){throw 'Missing configuration source.'}
        [void](New-Item -ItemType Directory -Path $destinationPath -ErrorAction Stop);$created=$true
        foreach($file in $expected.Keys){
            $path=$prefix+$file
            $item=& $GetJson "$base/contents/$($path)?ref=$Commit"
            if($item.type -cne 'file' -or $item.path -cne $path -or $item.encoding -cne 'base64' -or
                ($item.size -isnot [int] -and $item.size -isnot [long]) -or $item.size -lt 1 -or $item.size -gt 1MB -or
                $item.content -isnot [string] -or $item.content.Length -gt 2MB){throw 'Invalid source content.'}
            $bytes=[Convert]::FromBase64String($item.content)
            if($bytes.Length -ne $item.size){throw 'Invalid source size.'}
            $hash=[Security.Cryptography.SHA256]::Create()
            try {$digest=[Convert]::ToHexString($hash.ComputeHash($bytes)).ToLowerInvariant()} finally {$hash.Dispose()}
            if($digest -cne $expected[$file]){throw 'Unrecognized reviewed configuration.'}
            [IO.File]::WriteAllBytes((Join-Path $destinationPath $file),$bytes)
        }
        if(-not (Test-ReviewedDashboardSource -Root $destinationPath).allowed){throw 'Exported source integrity failed.'}
        $success=$true
        [pscustomobject]@{root=$destinationPath;commit=$Commit;tree=$treeId}
    } catch {throw 'Unable to export the complete reviewed dashboard configuration.'}
    finally {if($created -and -not $success){Remove-Item -LiteralPath $destinationPath -Recurse -Force -ErrorAction Stop}}
}
