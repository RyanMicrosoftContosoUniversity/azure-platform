function Test-RepositoryContent {
    [CmdletBinding()]
    param(
        [AllowEmptyCollection()][string[]]$TrackedFiles,
        [scriptblock]$ReadText,
        [string]$RepositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
    )
    $issues = [System.Collections.Generic.List[object]]::new()
    if (-not $PSBoundParameters.ContainsKey('TrackedFiles')) {
        $raw = & git -C $RepositoryRoot ls-files -z
        if ($LASTEXITCODE -ne 0 -or $null -eq $raw) { return [pscustomobject]@{ allowed = $false; issues = @([pscustomobject]@{ code = 'tracked-files-unavailable' }) } }
        $TrackedFiles = @($raw -split "`0" | Where-Object { $_ })
    }
    if (-not $ReadText) {
        $ReadText = {
            param($path)
            $full = [IO.Path]::GetFullPath((Join-Path $RepositoryRoot $path))
            $root = [IO.Path]::GetFullPath($RepositoryRoot).TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
            if (-not $full.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid tracked path.' }
            $item = Get-Item -LiteralPath $full -ErrorAction Stop
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.Length -gt 10MB) { throw 'Content requires manual review.' }
            $content = [IO.File]::ReadAllText($full)
            if ($content.Contains("`0")) { throw 'Binary content requires manual review.' }
            $content
        }
    }
    $patterns = @(
        '-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----',
        '\bgh[pousr]_[A-Za-z0-9]{36,255}\b',
        '\bAKIA[0-9A-Z]{16}\b',
        '(?i)\b(?:client_secret|password|api_key)\s*[:=]\s*["''][^"''\s$]{12,}["'']'
    )
    foreach ($path in $TrackedFiles) {
        $normalized = $path.Replace('\', '/')
        if (-not $normalized -or $normalized -match '(^/|(^|/)\.\.?(/|$)|:)') { $issues.Add([pscustomobject]@{ code = 'invalid-path'; path = $path }); continue }
        if ($normalized -match '(?i)(^|/)(?:\.terraform/|\.plans/|\.env(?:\..*)?$)' -and $normalized -notmatch '(?i)(^|/)\.env\.example$' -or $normalized -match '(?i)(\.tfstate(?:\..*)?$|\.tfplan(?:\..*)?$|\.tfvars(?:\.json)?$|\.tfbackend$|\.private\.[^/]+$|\.(?:pem|pfx|p12|key)$)') {
            $issues.Add([pscustomobject]@{ code = 'sensitive-artifact'; path = $path }); continue
        }
        try {
            $content = & $ReadText $path
            if ($null -eq $content) { throw 'Content unavailable.' }
            foreach ($pattern in $patterns) {
                if ($content -match $pattern) { $issues.Add([pscustomobject]@{ code = 'credential-pattern'; path = $path }); break }
            }
        } catch { $issues.Add([pscustomobject]@{ code = 'manual-review-required'; path = $path }) }
    }
    [pscustomobject]@{ allowed = ($issues.Count -eq 0); issues = @($issues.ToArray()) }
}
