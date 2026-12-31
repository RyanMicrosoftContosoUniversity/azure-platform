function Read-TerraformPlan {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Root, [Parameter(Mandatory)][string]$PlanPath, [Parameter(Mandatory)][string]$ExpectedDigest)
    if ($ExpectedDigest -cnotmatch '^[a-f0-9]{64}$') { throw 'Invalid plan identity.' }
    $overrides=@(Get-ChildItem Env: | Where-Object { $_.Name -match '^TF_CLI_ARGS(?:_|$)' })
    try {
        foreach($item in $overrides) { Remove-Item -LiteralPath "Env:$($item.Name)" }
        $rootPath=[IO.Path]::GetFullPath($Root)
        $planFile=[IO.Path]::GetFullPath($PlanPath)
        if (-not (Test-Path -LiteralPath $rootPath -PathType Container) -or -not (Test-Path -LiteralPath $planFile -PathType Leaf)) { throw 'Missing plan input.' }
        if ((Get-FileHash -LiteralPath $planFile -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant() -cne $ExpectedDigest) { throw 'Plan digest mismatch.' }
        $versionText=@(& terraform version '-json' 2>$null)
        if ($LASTEXITCODE -ne 0) { throw 'Terraform version unavailable.' }
        $version=($versionText -join [Environment]::NewLine) | ConvertFrom-Json -AsHashtable -ErrorAction Stop
        if ($version.terraform_version -cne '1.13.4') { throw 'Terraform version mismatch.' }
        $json=@(& terraform "-chdir=$rootPath" show '-json' '-no-color' $planFile 2>$null)
        if ($LASTEXITCODE -ne 0) { throw 'Plan rendering unavailable.' }
        if ((Get-FileHash -LiteralPath $planFile -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant() -cne $ExpectedDigest) { throw 'Plan changed while reading.' }
        $plan=($json -join [Environment]::NewLine) | ConvertFrom-Json -AsHashtable -Depth 100 -ErrorAction Stop
        if ($plan.format_version -cne '1.2' -or $plan.terraform_version -cne '1.13.4' -or
            $plan.complete -isnot [bool] -or -not $plan.complete -or $plan.errored -isnot [bool] -or $plan.errored) { throw 'Incomplete plan.' }
        $plan
    } catch { throw 'Unable to verify the saved Terraform plan.' }
    finally { foreach($item in $overrides) { Set-Item -LiteralPath "Env:$($item.Name)" -Value $item.Value } }
}
