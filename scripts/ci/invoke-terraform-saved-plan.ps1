. (Join-Path $PSScriptRoot 'test-backend-key.ps1')

function Invoke-TerraformSavedPlan {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Root,
        [Parameter(Mandatory)][string]$PlanPath,
        [Parameter(Mandatory)][string]$RenderingPath,
        [Parameter(Mandatory)][string]$DataDirectory,
        [Parameter(Mandatory)]$Backend,
        [Parameter(Mandatory)][string]$Stack,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Assignments,
        [Parameter(Mandatory)]$Listing,
        [Parameter(Mandatory)][ValidateSet('new','adopted')][string]$Mode,
        [string]$VariableFilePath
    )
    if ($Backend.key -cnotmatch '^[A-Za-z0-9._/-]+$' -or $Backend.key -match '(^/|/$|//|(^|/)\.\.?(/|$))' -or
        -not (Test-BackendKey -Backend $Backend -Stack $Stack -Assignments $Assignments -Listing $Listing -Mode $Mode).allowed) { throw 'Backend key is not authorized.' }
    $repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..')).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
    $rootPath=[IO.Path]::GetFullPath($Root);$planFile=[IO.Path]::GetFullPath($PlanPath)
    $renderFile=[IO.Path]::GetFullPath($RenderingPath);$dataPath=[IO.Path]::GetFullPath($DataDirectory)
    $paths=@($rootPath,$planFile,$renderFile,$dataPath)
    if (@($paths | Select-Object -Unique).Count -ne 4 -or -not (Test-Path -LiteralPath $rootPath -PathType Container)) { throw 'Invalid plan paths.' }
    $rootPrefix=$rootPath.TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
    foreach($path in @($planFile,$renderFile,$dataPath)) {
        if($path.StartsWith($rootPrefix,[StringComparison]::OrdinalIgnoreCase)){throw 'Planning output must be separate from configuration.'}
    }
    foreach($path in $paths) {
        if ($path.StartsWith($repo,[StringComparison]::OrdinalIgnoreCase)) { throw 'Planning paths must be outside the repository.' }
        $parent=if($path -eq $rootPath){$path}else{[IO.Path]::GetDirectoryName($path)}
        for($item=Get-Item -LiteralPath $parent -ErrorAction Stop;$item;$item=$item.Parent) {
            if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Planning paths must not use symbolic links.'}
        }
    }
    foreach($path in @($planFile,$renderFile,$dataPath)){if(Test-Path -LiteralPath $path){throw 'Planning output already exists.'}}
    if ($VariableFilePath) {
        $variableFile=[IO.Path]::GetFullPath($VariableFilePath)
        $item=Get-Item -LiteralPath $variableFile -ErrorAction Stop
        if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid protected input.'}
    }
    $createdPlan=$false;$createdRendering=$false;$createdData=$false;$success=$false;$cleared=$false;$saved=@()
    try {
        $s=[IO.File]::Open($planFile,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);$s.Dispose();$createdPlan=$true
        $s=[IO.File]::Open($renderFile,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);$s.Dispose();$createdRendering=$true
        [void](New-Item -ItemType Directory -Path $dataPath -ErrorAction Stop);$createdData=$true
        $config=Join-Path $dataPath 'terraform.rc';[IO.File]::WriteAllText($config,'provider_installation { direct {} }')
        $saved=@(Get-ChildItem Env: | Where-Object { $_.Name -match '^(TF_CLI_ARGS(?:_|$)|TF_VAR_|TF_TOKEN_|TF_CLI_CONFIG_FILE$|TF_PLUGIN_CACHE_DIR$|TF_WORKSPACE$|TF_DATA_DIR$|TF_LOG(?:_PATH)?$|TERRAFORM_CONFIG$|TFE_TOKEN$)' })
        $cleared=$true;foreach($entry in $saved){Remove-Item -LiteralPath "Env:$($entry.Name)"}
        $env:TF_DATA_DIR=$dataPath;$env:TF_CLI_CONFIG_FILE=$config
        $version=@(& terraform version -json 2>&1)
        if($LASTEXITCODE -ne 0 -or (($version -join "`n") | ConvertFrom-Json -ErrorAction Stop).terraform_version -cne '1.13.4'){throw 'Terraform version mismatch.'}
        $null=@(& terraform "-chdir=$rootPath" init '-input=false' '-lockfile=readonly' '-reconfigure' '-no-color' '-backend-config=resource_group_name=terraform-foundation-rg' '-backend-config=storage_account_name=terraformsaeheus2' '-backend-config=container_name=tf-state-container' "-backend-config=key=$($Backend.key)" '-backend-config=use_azuread_auth=true' 2>&1)
        if($LASTEXITCODE -ne 0){throw 'Terraform initialization failed.'}
        $args=@("-chdir=$rootPath",'plan','-input=false','-no-color','-lock-timeout=5m',"-out=$planFile")
        if($VariableFilePath){$args+=@("-var-file=$variableFile")}
        $null=@(& terraform @args 2>&1)
        if($LASTEXITCODE -ne 0){throw 'Terraform planning failed.'}
        $digest=(Get-FileHash -LiteralPath $planFile -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
        $rendering=@(& terraform "-chdir=$rootPath" show '-no-color' $planFile 2>&1)
        if($LASTEXITCODE -ne 0 -or (Get-FileHash -LiteralPath $planFile -Algorithm SHA256).Hash.ToLowerInvariant() -cne $digest){throw 'Plan rendering failed.'}
        [IO.File]::WriteAllLines($renderFile,[string[]]$rendering,[Text.UTF8Encoding]::new($false))
        $success=$true
    } finally {
        if($cleared){
            Get-ChildItem Env: | Where-Object { $_.Name -match '^(TF_CLI_ARGS(?:_|$)|TF_VAR_|TF_TOKEN_|TF_CLI_CONFIG_FILE$|TF_PLUGIN_CACHE_DIR$|TF_WORKSPACE$|TF_DATA_DIR$|TF_LOG(?:_PATH)?$|TERRAFORM_CONFIG$|TFE_TOKEN$)' } | ForEach-Object {Remove-Item -LiteralPath "Env:$($_.Name)"}
            foreach($entry in $saved){Set-Item -LiteralPath "Env:$($entry.Name)" -Value $entry.Value}
        }
        if(-not $success){
            if($createdPlan){Remove-Item -LiteralPath $planFile -Force -ErrorAction SilentlyContinue}
            if($createdRendering){Remove-Item -LiteralPath $renderFile -Force -ErrorAction SilentlyContinue}
            if($createdData){Remove-Item -LiteralPath $dataPath -Recurse -Force -ErrorAction SilentlyContinue}
        }
    }
}
