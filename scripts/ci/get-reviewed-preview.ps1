. (Join-Path $PSScriptRoot 'get-recreation-preview.ps1')

function Get-ReviewedDashboardPreview {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Repository, [Parameter(Mandatory)][string]$Commit, [string]$Token, [scriptblock]$GetJson)
    $unavailable=[pscustomobject]@{available=$false;artifactKind='preview';reason='Safe preview unavailable for this configuration.'}
    if ($Repository -cne 'RyanMicrosoftContosoUniversity/azure-platform' -or $Commit -cnotmatch '^[a-f0-9]{40}$') { return $unavailable }
    if (-not $GetJson) {
        if (-not $Token) { return $unavailable }
        $headers=@{Authorization="Bearer $Token";Accept='application/vnd.github+json';'X-GitHub-Api-Version'='2022-11-28';'User-Agent'='terraform-foundation-preview'}
        $GetJson={param($uri) Invoke-RestMethod -Method Get -Uri $uri -Headers $headers -MaximumRedirection 0 -ErrorAction Stop}
    }
    $directory=$null
    try {
        $directory=New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ('reviewed-preview-'+[guid]::NewGuid().ToString('N'))) -ErrorAction Stop
        foreach($file in @('main.tf','variables.tf','.terraform.lock.hcl')) {
            $path="stacks/resource-groups/dashboards/$file"
            $item=& $GetJson "https://api.github.com/repos/$Repository/contents/$($path)?ref=$Commit"
            if ($item.type -cne 'file' -or $item.path -cne $path -or $item.encoding -cne 'base64' -or
                ($item.size -isnot [int] -and $item.size -isnot [long]) -or $item.size -lt 1 -or $item.size -gt 1MB -or
                $item.content -isnot [string] -or $item.content.Length -gt 2MB) { return $unavailable }
            $bytes=[Convert]::FromBase64String($item.content)
            if ($bytes.Length -ne $item.size) { return $unavailable }
            [IO.File]::WriteAllBytes((Join-Path $directory.FullName $file),$bytes)
        }
        Get-RecreationPreview -SourceRoot $directory.FullName
    } catch { $unavailable }
    finally { if($directory){Remove-Item -LiteralPath $directory.FullName -Recurse -Force -ErrorAction Stop} }
}
