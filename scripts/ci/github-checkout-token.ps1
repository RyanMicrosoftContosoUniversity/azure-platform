function Get-CheckoutGitHubHeaderKey {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$RepositoryPath)
    $remotes=@(& git -C $RepositoryPath config --local --get-all 'remote.origin.url' 2>$null)
    if($LASTEXITCODE -ne 0 -or $remotes.Count -ne 1){throw 'Invalid checkout origin.'}
    $uri=$null
    if(-not [Uri]::TryCreate([string]$remotes[0],[UriKind]::Absolute,[ref]$uri) -or
        $uri.Scheme -cne 'https' -or $uri.Host -ine 'github.com' -or -not $uri.IsDefaultPort -or
        $uri.UserInfo -or $uri.Query -or $uri.Fragment -or
        $uri.AbsolutePath -inotmatch '^/RyanMicrosoftContosoUniversity/azure-platform(?:\.git)?$'){throw 'Invalid checkout origin.'}
    "http.$($uri.AbsoluteUri).extraheader"
}

function Get-CheckoutGitHubToken {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$RepositoryPath)
    try {
        $key=Get-CheckoutGitHubHeaderKey -RepositoryPath $RepositoryPath
        $headers=@(& git -C $RepositoryPath config --local --get-all $key 2>$null)
        if($LASTEXITCODE -ne 0 -or $headers.Count -ne 1 -or $headers[0] -notmatch '(?i)^authorization:\s*basic\s+([A-Za-z0-9+/=]+)$'){throw 'Invalid checkout authorization.'}
        $decoded=[Text.UTF8Encoding]::new($false,$true).GetString([Convert]::FromBase64String($Matches[1]))
        $colon=$decoded.IndexOf(':')
        if($colon -lt 1){throw 'Invalid checkout authorization.'}
        $token=$decoded.Substring($colon+1)
        if($token -cnotmatch '^[A-Za-z0-9_-]{20,255}$'){throw 'Invalid checkout authorization.'}
        $token
    } catch {throw 'Authenticated GitHub service-connection checkout is unavailable.'}
}

function Clear-CheckoutGitHubToken {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$RepositoryPath)
    $key=Get-CheckoutGitHubHeaderKey -RepositoryPath $RepositoryPath
    $null=@(& git -C $RepositoryPath config --local --get-all $key 2>$null)
    if($LASTEXITCODE -eq 1){return}
    if($LASTEXITCODE -ne 0){throw 'Unable to inspect checkout authorization.'}
    $null=@(& git -C $RepositoryPath config --local --unset-all $key 2>$null)
    if($LASTEXITCODE -ne 0){throw 'Unable to remove checkout authorization.'}
}
