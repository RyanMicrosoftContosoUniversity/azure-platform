. (Join-Path $PSScriptRoot 'test-reviewed-dashboard-source.ps1')
. (Join-Path $PSScriptRoot 'test-provider-dependencies.ps1')

function Invoke-DashboardProviderInspection {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Root, [Parameter(Mandatory)][string]$ScratchRoot, [hashtable]$ExportSourceHashes)
    $denied=[pscustomobject]@{allowed=$false}
    $directory=$null;$saved=@();$cleared=$false
    try {
        $sourceArgs=@{Root=$Root};$export=$PSBoundParameters.ContainsKey('ExportSourceHashes')
        if($export){$sourceArgs.ExpectedHashes=$ExportSourceHashes}
        if(-not (Test-ReviewedDashboardSource @sourceArgs).allowed){return $denied}
        $scratch=Get-Item -LiteralPath $ScratchRoot -ErrorAction Stop
        $repository=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..')).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
        $scratchPath=[IO.Path]::GetFullPath($scratch.FullName).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
        if(-not $scratch.PSIsContainer -or $scratchPath.StartsWith($repository,[StringComparison]::OrdinalIgnoreCase)){return $denied}
        for($item=$scratch;$item;$item=$item.Parent){if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){return $denied}}
        $directory=New-Item -ItemType Directory -Path (Join-Path $scratch.FullName ('provider-review-'+[guid]::NewGuid().ToString('N'))) -ErrorAction Stop
        $local=Join-Path $directory.FullName 'root';$data=Join-Path $directory.FullName 'data'
        [void](New-Item -ItemType Directory -Path $local -ErrorAction Stop)
        $hashes=if($export){$ExportSourceHashes}else{Get-ReviewedDashboardSourceHashes}
        $copy=@('main.tf','variables.tf','imports.tf','.terraform.lock.hcl')
        if($export){$copy+=@('dashboard-properties.json')}
        foreach($file in $copy){
            Copy-Item -LiteralPath (Join-Path $Root $file) -Destination (Join-Path $local $file) -ErrorAction Stop
            if((Get-FileHash -LiteralPath (Join-Path $local $file) -Algorithm SHA256).Hash.ToLowerInvariant() -cne $hashes[$file]){return $denied}
        }
        $versions=if($export){@'
terraform {
  required_version = "= 1.13.4"
  required_providers {
    azurerm = {
      source = "hashicorp/azurerm"
      version = "= 4.80.0"
    }
  }
  backend "local" {}
}
provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
  resource_provider_registrations = "none"
}
'@}else{@'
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
'@}
        [IO.File]::WriteAllText((Join-Path $local 'versions.tf'),$versions)
        $config=Join-Path $directory.FullName 'terraform.rc';[IO.File]::WriteAllText($config,'provider_installation { direct {} }')
        $saved=@(Get-ChildItem Env: | Where-Object { $_.Name -match '^(ARM_|AZURE_|TF_|TFE_|TERRAFORM_CONFIG$|SYSTEM_ACCESSTOKEN$|GH_TOKEN$|GITHUB_TOKEN$)' })
        $cleared=$true;foreach($entry in $saved){Remove-Item -LiteralPath "Env:$($entry.Name)"}
        $env:TF_DATA_DIR=$data;$env:TF_CLI_CONFIG_FILE=$config;$env:TF_IN_AUTOMATION='true'
        $version=@(& terraform version -json 2>&1)
        if($LASTEXITCODE -ne 0 -or (($version -join "`n") | ConvertFrom-Json -ErrorAction Stop).terraform_version -cne '1.13.4'){return $denied}
        $null=@(& terraform "-chdir=$local" init '-input=false' '-lockfile=readonly' '-no-color' 2>&1)
        if($LASTEXITCODE -ne 0){return $denied}
        $result=Invoke-TerraformProviderInspection -Root $local -DataDirectory $data -ScratchRoot $scratch.FullName -AzureRmApproved:$export
        if(-not $result.allowed -or -not (Test-ReviewedDashboardSource @sourceArgs).allowed){return $denied}
        [pscustomobject]@{allowed=$true}
    } catch { $denied }
    finally {
        if($cleared){
            Get-ChildItem Env: | Where-Object { $_.Name -match '^(ARM_|AZURE_|TF_|TFE_|TERRAFORM_CONFIG$|SYSTEM_ACCESSTOKEN$|GH_TOKEN$|GITHUB_TOKEN$)' } | ForEach-Object {Remove-Item -LiteralPath "Env:$($_.Name)"}
            foreach($entry in $saved){Set-Item -LiteralPath "Env:$($entry.Name)" -Value $entry.Value}
        }
        if($directory){Remove-Item -LiteralPath $directory.FullName -Recurse -Force -ErrorAction Stop}
    }
}
