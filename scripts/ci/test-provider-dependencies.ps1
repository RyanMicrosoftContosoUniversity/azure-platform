function Test-ProviderDependencies {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Graph, [switch]$AzureRmApproved)
    $denied = [pscustomobject]@{ allowed = $false }
    if ($Graph.complete -isnot [bool] -or -not $Graph.complete -or $null -eq $Graph.providers -or $null -eq $Graph.modules) { return $denied }
    foreach ($provider in $Graph.providers) {
        if ($provider -ceq 'registry.terraform.io/azure/azapi') { continue }
        if ($provider -ceq 'registry.terraform.io/hashicorp/azurerm' -and $AzureRmApproved) { continue }
        return $denied
    }

    $modules = [System.Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
    foreach ($module in $Graph.modules) {
        if ([string]::IsNullOrWhiteSpace([string]$module.name) -or $null -eq $module.children -or $modules.ContainsKey([string]$module.name)) { return $denied }
        $modules.Add([string]$module.name, $module)
    }
    if (-not $modules.ContainsKey('root')) { return $denied }
    $visited = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $pending = [System.Collections.Generic.Stack[string]]::new()
    $pending.Push('root')
    while ($pending.Count -gt 0) {
        $name = $pending.Pop()
        if (-not $visited.Add($name)) { continue }
        foreach ($child in $modules[$name].children) {
            if (-not $child -or -not $modules.ContainsKey([string]$child)) { return $denied }
            $pending.Push([string]$child)
        }
    }
    [pscustomobject]@{ allowed = ($visited.Count -eq $modules.Count) }
}

function ConvertFrom-TerraformProviderReport {
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Report, [int]$ExitCode)
    $incomplete = [pscustomobject]@{ complete = $false; providers = @() }
    if ($ExitCode -ne 0 -or -not $Report) { return $incomplete }
    $lines = @($Report -split "`r?`n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    if ($lines.Count -lt 2 -or $lines[0].Trim() -cne 'Providers required by configuration:' -or $lines[1].Trim() -cne '.') { return $incomplete }
    $providers = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($line in @($lines | Select-Object -Skip 2)) {
        if ($line -match '^\s*[^A-Za-z0-9._\[\]/:-]*provider\[([^\]]+)\](?:\s+.*)?\s*$') {
            $provider = $Matches[1]
            if ($provider -cnotmatch '^[a-z0-9.-]+/[a-z0-9_-]+/[a-z0-9_-]+$') { return $incomplete }
            [void]$providers.Add($provider)
        } elseif ($line -notmatch '^\s*[^A-Za-z0-9._\[\]/:-]*module\.[A-Za-z0-9_-]+\s*$') { return $incomplete }
    }
    [pscustomobject]@{ complete = $true; providers = @($providers) }
}

function Test-TerraformProviderReport {
    [CmdletBinding()]
    param([AllowEmptyString()][string]$Report, [int]$ExitCode, [switch]$AzureRmApproved)
    $parsed = ConvertFrom-TerraformProviderReport -Report $Report -ExitCode $ExitCode
    if (-not $parsed.complete) { return [pscustomobject]@{ allowed = $false } }
    foreach ($provider in $parsed.providers) {
        if ($provider -ceq 'registry.terraform.io/azure/azapi') { continue }
        if ($provider -ceq 'registry.terraform.io/hashicorp/azurerm' -and $AzureRmApproved) { continue }
        return [pscustomobject]@{ allowed = $false }
    }
    [pscustomobject]@{ allowed = $true }
}

function Invoke-TerraformProviderInspection {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Root, [Parameter(Mandatory)][string]$DataDirectory, [Parameter(Mandatory)][string]$ScratchRoot, [switch]$AzureRmApproved)
    $denied = [pscustomobject]@{ allowed = $false }
    try {
        $scratch = [IO.Path]::GetFullPath($ScratchRoot).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
        $rootPath = [IO.Path]::GetFullPath($Root)
        $dataPath = [IO.Path]::GetFullPath($DataDirectory)
        $repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..')).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
        if ($rootPath.StartsWith($repo,[StringComparison]::OrdinalIgnoreCase) -or
            -not $rootPath.StartsWith($scratch,[StringComparison]::OrdinalIgnoreCase) -or
            -not $dataPath.StartsWith($scratch,[StringComparison]::OrdinalIgnoreCase)) { return $denied }
        foreach ($path in @($rootPath,$dataPath)) {
            for ($item=Get-Item -LiteralPath $path -ErrorAction Stop; $item; $item=$item.Parent) {
                if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $denied }
            }
        }
        if ((Test-Path -LiteralPath (Join-Path $rootPath 'terraform.tfstate')) -or (Test-Path -LiteralPath (Join-Path $rootPath 'terraform.tfstate.d'))) { return $denied }
        $backendPath=Join-Path $dataPath 'terraform.tfstate'
        $metadata=Get-Content -Raw -LiteralPath $backendPath -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        if ($metadata.version -ne 3 -or $metadata.backend.type -cne 'local' -or $metadata.backend.config.path -or $metadata.backend.config.workspace_dir) { return $denied }
        $oldData = $env:TF_DATA_DIR
        $oldWorkspace = $env:TF_WORKSPACE
        $cliArgs = @(Get-ChildItem Env: | Where-Object { $_.Name -match '^TF_CLI_ARGS(?:_|$)' })
        try {
            $env:TF_DATA_DIR=$dataPath
            Remove-Item Env:TF_WORKSPACE -ErrorAction SilentlyContinue
            foreach ($entry in $cliArgs) { Remove-Item -LiteralPath "Env:$($entry.Name)" }
            $report = & terraform "-chdir=$rootPath" providers -no-color 2>&1
            $exitCode = $LASTEXITCODE
        } finally {
            if ($null -eq $oldData) { Remove-Item Env:TF_DATA_DIR -ErrorAction SilentlyContinue } else { $env:TF_DATA_DIR=$oldData }
            if ($null -eq $oldWorkspace) { Remove-Item Env:TF_WORKSPACE -ErrorAction SilentlyContinue } else { $env:TF_WORKSPACE=$oldWorkspace }
            foreach ($entry in $cliArgs) { Set-Item -LiteralPath "Env:$($entry.Name)" -Value $entry.Value }
        }
        Test-TerraformProviderReport -Report ($report -join "`n") -ExitCode $exitCode -AzureRmApproved:$AzureRmApproved
    } catch { $denied }
}
