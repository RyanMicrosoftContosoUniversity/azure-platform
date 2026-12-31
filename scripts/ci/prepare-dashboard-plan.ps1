. (Join-Path $PSScriptRoot 'test-pilot-review-authorization.ps1')
. (Join-Path $PSScriptRoot 'test-reviewed-dashboard-source.ps1')
. (Join-Path $PSScriptRoot 'test-dashboard-scope-manifest.ps1')

function Prepare-DashboardPlan {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$ManifestPath, [Parameter(Mandatory)][string]$ScratchRoot,
        [Parameter(Mandatory)][string]$Repository, [Parameter(Mandatory)][int]$PullRequestNumber,
        [Parameter(Mandatory)][string]$Commit, [Parameter(Mandatory)][string]$RequiredBase, [Parameter(Mandatory)][string]$Environment,
        [Parameter(Mandatory)][string[]]$TrustedReviewers, [Parameter(Mandatory)][string]$Token,
        [scriptblock]$GetJson
    )
    $denied=[pscustomobject]@{allowed=$false};$directory=$null;$success=$false
    try {
        if($Repository -notmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' -or $PullRequestNumber -lt 1 -or
            $Commit -cnotmatch '^[a-f0-9]{40}$' -or -not $Token){return $denied}
        $scratch=Get-Item -LiteralPath $ScratchRoot -Force -ErrorAction Stop
        $manifestFile=Get-Item -LiteralPath $ManifestPath -Force -ErrorAction Stop
        $repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..')).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
        if(-not $scratch.PSIsContainer -or $manifestFile.PSIsContainer -or ($manifestFile.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
            ([IO.Path]::GetFullPath($scratch.FullName).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar).StartsWith($repo,[StringComparison]::OrdinalIgnoreCase) -or
            [IO.Path]::GetFullPath($manifestFile.FullName).StartsWith($repo,[StringComparison]::OrdinalIgnoreCase)){return $denied}
        for($item=$scratch;$item;$item=$item.Parent){if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){return $denied}}
        for($item=$manifestFile.Directory;$item;$item=$item.Parent){if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){return $denied}}
        $review=Get-AuthenticatedPullRequestReview -Repository $Repository -PullRequestNumber $PullRequestNumber -Token $Token
        $authorization=Test-PilotReviewAuthorization -ManifestPath $ManifestPath -PullRequest $review.PullRequest -Reviews $review.Reviews -ReviewsComplete $review.ReviewsComplete -ExpectedPr $PullRequestNumber -ExpectedCommit $Commit -RequiredBase $RequiredBase -TrustedReviewers $TrustedReviewers -Repository $Repository
        if(-not $authorization.allowed){return $denied}
        $manifest=Get-Content -Raw -LiteralPath $ManifestPath -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        if((Get-FileHash -LiteralPath $ManifestPath -Algorithm SHA256).Hash.ToLowerInvariant() -cne $authorization.digest){return $denied}
        $scope=Test-DashboardScopeManifest -Manifest $manifest -Environment $Environment -Reviewer $authorization.reviewer
        if(-not $scope.allowed){return $denied}
        $hashes=$scope.sourceHashes
        $files=@('main.tf','variables.tf','versions.tf','imports.tf','.terraform.lock.hcl','dashboard-properties.json')
        if(-not $GetJson){
            $headers=@{Authorization="Bearer $Token";Accept='application/vnd.github+json';'X-GitHub-Api-Version'='2022-11-28';'User-Agent'='terraform-foundation-plan'}
            $GetJson={param($uri) Invoke-RestMethod -Method Get -Uri $uri -Headers $headers -MaximumRedirection 0 -ErrorAction Stop}
        }
        $commitObject=& $GetJson "https://api.github.com/repos/$Repository/git/commits/$Commit"
        if($commitObject.sha -cne $Commit -or $commitObject.tree.sha -cnotmatch '^[a-f0-9]{40}$'){return $denied}
        $directory=New-Item -ItemType Directory -Path (Join-Path $scratch.FullName ('dashboard-reviewed-'+[guid]::NewGuid().ToString('N'))) -ErrorAction Stop
        foreach($name in $files){
            $path="stacks/resource-groups/dashboards/$name"
            $file=& $GetJson "https://api.github.com/repos/$Repository/contents/$($path)?ref=$Commit"
            if($file.type -cne 'file' -or $file.path -cne $path -or $file.encoding -cne 'base64' -or
                ($file.size -isnot [int] -and $file.size -isnot [long]) -or $file.size -lt 1 -or $file.size -gt 1MB -or
                $file.content -isnot [string] -or $file.content.Length -gt 2MB){return $denied}
            $bytes=[Convert]::FromBase64String($file.content)
            if($bytes.Length -ne $file.size){return $denied}
            $stream=[IO.File]::Open((Join-Path $directory.FullName $name),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
            try{$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
        }
        if(-not (Test-ReviewedDashboardSource -Root $directory.FullName -ExpectedHashes $hashes).allowed -or
            (Get-FileHash -LiteralPath $ManifestPath -Algorithm SHA256).Hash.ToLowerInvariant() -cne $authorization.digest){return $denied}
        $success=$true
        [pscustomobject]@{allowed=$true;root=$directory.FullName;manifestDigest=$authorization.digest;reviewer=$authorization.reviewer;tree=[string]$commitObject.tree.sha}
    } catch { $denied }
    finally {if($directory -and -not $success){Remove-Item -LiteralPath $directory.FullName -Recurse -Force -ErrorAction Stop}}
}
