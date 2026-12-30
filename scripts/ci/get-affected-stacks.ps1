function Get-AffectedStacks {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][string[]]$ChangedPaths,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Stacks,
        [AllowEmptyString()][string]$TargetEnvironment,
        [ValidateSet('feature', 'release', 'hotfix')][string]$BranchType
    )
    if (-not $TargetEnvironment -or $TargetEnvironment -notmatch '^[a-zA-Z0-9][a-zA-Z0-9._-]*$') { throw 'An explicit valid target environment is required.' }
    if (-not $BranchType -or -not $ChangedPaths.Count -or -not $Stacks.Count) { throw 'Branch type, changed paths and stack mapping are required.' }
    $names = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $roots = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($stack in $Stacks) {
        $root = ([string]$stack.root).Replace('\', '/').TrimEnd('/')
        if (-not $stack.name -or -not $root -or $root -match '(^/|(^|/)\.\.?(/|$)|:)') { throw 'Invalid stack mapping.' }
        if (-not $names.Add([string]$stack.name) -or -not $roots.Add($root)) { throw 'Duplicate stack mapping.' }
        foreach ($module in @($stack.modules)) {
            if ($module -and (([string]$module).Replace('\', '/') -match '(^/|(^|/)\.\.?(/|$)|:)')) { throw 'Invalid module mapping.' }
        }
    }
    $affected = @{}
    foreach ($changed in $ChangedPaths) {
        $path = $changed.Replace('\', '/')
        if (-not $path -or $path -match '(^/|(^|/)\.\.?(/|$)|:)') { throw 'Invalid changed path.' }
        $matched = $false
        foreach ($stack in $Stacks) {
            $root = ([string]$stack.root).Replace('\', '/').TrimEnd('/')
            $paths = @($root) + @($stack.modules)
            foreach ($candidate in $paths) {
                if (-not $candidate) { continue }
                $candidate = ([string]$candidate).Replace('\', '/').TrimEnd('/')
                if ($path.Equals($candidate, [StringComparison]::Ordinal) -or $path.StartsWith($candidate + '/', [StringComparison]::Ordinal)) {
                    $matched = $true
                    $affected[([string]$stack.name).ToLowerInvariant()] = [pscustomobject]@{ name = $stack.name; root = $root; environment = $TargetEnvironment }
                }
            }
        }
        if (-not $matched) { throw 'A changed path has no approved stack mapping.' }
    }
    @($affected.Values | Sort-Object name)
}
