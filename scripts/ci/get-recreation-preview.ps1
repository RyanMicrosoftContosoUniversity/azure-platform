. (Join-Path $PSScriptRoot 'test-reviewed-dashboard-source.ps1')

function Get-RecreationPreview {
    [CmdletBinding()]
    param([string]$SourceRoot = (Join-Path $PSScriptRoot '..\..\stacks\resource-groups\dashboards'))
    $unavailable=[pscustomobject]@{available=$false;artifactKind='preview';reason='Safe preview unavailable for this configuration.'}
    $hashes=Get-ReviewedDashboardSourceHashes
    $expected=@{'main.tf'=$hashes['main.tf'];'variables.tf'=$hashes['variables.tf'];'.terraform.lock.hcl'=$hashes['.terraform.lock.hcl']}
    $directory=$null;$saved=@();$environmentCleared=$false
    try {
        $source=Get-Item -LiteralPath $SourceRoot -ErrorAction Stop
        if (-not $source.PSIsContainer) { return $unavailable }
        for($item=$source;$item;$item=$item.Parent) { if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){return $unavailable} }
        foreach($file in $expected.Keys) {
            $item=Get-Item -LiteralPath (Join-Path $source.FullName $file) -Force -ErrorAction Stop
            if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
                (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant() -cne $expected[$file]) { return $unavailable }
        }
        $directory=New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ('tf-preview-'+[guid]::NewGuid().ToString('N'))) -ErrorAction Stop
        $root=Join-Path $directory.FullName 'root';$data=Join-Path $directory.FullName 'data'
        [void](New-Item -ItemType Directory -Path $root -ErrorAction Stop)
        foreach($file in $expected.Keys) {
            Copy-Item -LiteralPath (Join-Path $source.FullName $file) -Destination (Join-Path $root $file) -ErrorAction Stop
            if ((Get-FileHash -LiteralPath (Join-Path $root $file) -Algorithm SHA256).Hash.ToLowerInvariant() -cne $expected[$file]) { return $unavailable }
        }
        $versions=@'
terraform {
  required_version = "= 1.13.4"
  required_providers {
    azapi = {
      source = "Azure/azapi"
      version = "= 2.14.0"
    }
  }
  backend "local" {}
}
provider "azapi" {
  subscription_id = var.subscription_id
}
'@
        $test=@'
mock_provider "azapi" {}
variables {
  subscription_id = "00000000-0000-0000-0000-000000000001"
  dashboard_template_path = "dashboard-input.json"
}
run "preview_create" {
  command = plan
}
'@
        [IO.File]::WriteAllText((Join-Path $root 'versions.tf'),$versions)
        [IO.File]::WriteAllText((Join-Path $root 'preview.tftest.hcl'),$test)
        [IO.File]::WriteAllText((Join-Path $root 'dashboard-input.json'),'{"mode":"synthetic","reference":"synthetic"}')
        $config=Join-Path $directory.FullName 'terraform.rc'
        [IO.File]::WriteAllText($config,'provider_installation { direct {} }')
        $saved=@(Get-ChildItem Env: | Where-Object { $_.Name -match '^(ARM_|AZURE_|TF_|TFE_|TERRAFORM_CONFIG$|SYSTEM_ACCESSTOKEN$|GH_TOKEN$|GITHUB_TOKEN$)' })
        $environmentCleared=$true
        foreach($entry in $saved){Remove-Item -LiteralPath "Env:$($entry.Name)"}
        $env:TF_DATA_DIR=$data;$env:TF_CLI_CONFIG_FILE=$config;$env:TF_IN_AUTOMATION='true'
        $version=@(& terraform version -json 2>&1)
        if ($LASTEXITCODE -ne 0 -or (($version -join "`n") | ConvertFrom-Json -ErrorAction Stop).terraform_version -cne '1.13.4') { return $unavailable }
        $output=@(& terraform "-chdir=$root" test -json -verbose 2>&1)
        $events=@($output | ForEach-Object { try { $_ | ConvertFrom-Json -ErrorAction Stop } catch {} })
        $missing=@($events | Where-Object { $_.type -eq 'diagnostic' -and $_.diagnostic.summary -match 'no package.*cached' }).Count -gt 0
        if ($missing) {
            $null=@(& terraform "-chdir=$root" init -backend=false -lockfile=readonly -input=false -no-color 2>&1)
            if ($LASTEXITCODE -ne 0) { return $unavailable }
            $output=@(& terraform "-chdir=$root" test -json -verbose 2>&1)
            $events=@($output | ForEach-Object { try { $_ | ConvertFrom-Json -ErrorAction Stop } catch {} })
        }
        if ($LASTEXITCODE -ne 0) { return $unavailable }
        $runs=@($events | Where-Object { $_.type -eq 'test_run' -and $_.test_run.progress -eq 'complete' })
        $plans=@($events | Where-Object { $_.type -eq 'test_plan' })
        if ($runs.Count -ne 1 -or $runs[0].test_run.status -cne 'pass' -or $plans.Count -ne 1) { return $unavailable }
        $changes=@($plans[0].test_plan.resource_changes)
        $addresses=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        foreach($change in $changes) {
            if ($change.mode -cne 'managed' -or ($change.change.actions -join ',') -cne 'create' -or
                $null -ne $change.change.importing -or -not $addresses.Add([string]$change.address)) { return $unavailable }
        }
        if ($addresses.Count -ne 2 -or -not $addresses.Contains('azapi_resource.dashboard') -or -not $addresses.Contains('azapi_resource.resource_group')) { return $unavailable }
        [pscustomobject]@{available=$true;artifactKind='preview';createCount=2}
    } catch { $unavailable }
    finally {
        if($environmentCleared){
            Get-ChildItem Env: | Where-Object { $_.Name -match '^(ARM_|AZURE_|TF_|TFE_|TERRAFORM_CONFIG$|SYSTEM_ACCESSTOKEN$|GH_TOKEN$|GITHUB_TOKEN$)' } | ForEach-Object {Remove-Item -LiteralPath "Env:$($_.Name)"}
            foreach($entry in $saved){Set-Item -LiteralPath "Env:$($entry.Name)" -Value $entry.Value}
        }
        if($directory){Remove-Item -LiteralPath $directory.FullName -Recurse -Force -ErrorAction Stop}
    }
}
