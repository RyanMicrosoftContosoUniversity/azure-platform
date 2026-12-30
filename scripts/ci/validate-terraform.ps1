param([string]$RepositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path)

$ErrorActionPreference = 'Stop'
foreach ($entry in @(Get-ChildItem Env:)) {
    if ($entry.Name -match '^(ARM_|AZURE_|TF_VAR_|TF_TOKEN_|TF_CLI_ARGS(?:_|$)|TF_CLI_CONFIG_FILE$|TF_PLUGIN_CACHE_DIR$|TF_WORKSPACE$|TF_DATA_DIR$|TF_LOG(?:_PATH)?$|TERRAFORM_CONFIG$|TFE_TOKEN$|SYSTEM_ACCESSTOKEN$)') { Remove-Item -LiteralPath "Env:$($entry.Name)" }
}
$version = (& terraform version -json | ConvertFrom-Json).terraform_version
if ($LASTEXITCODE -ne 0 -or $version -ne '1.13.4') { throw 'Terraform 1.13.4 is required.' }
& terraform fmt -check -recursive $RepositoryRoot
if ($LASTEXITCODE -ne 0) { throw 'Terraform formatting check failed.' }
$stackPath = Join-Path $RepositoryRoot 'stacks'
$roots = @(Get-ChildItem -LiteralPath $stackPath -Filter '*.tf' -File -Recurse | Where-Object { $_.FullName -notmatch '[/\\]\.terraform[/\\]' } | ForEach-Object { $_.DirectoryName } | Sort-Object -Unique)
if (-not $roots.Count) { throw 'No Terraform roots found.' }
$tempRoot = if ($env:AGENT_TEMPDIRECTORY) { $env:AGENT_TEMPDIRECTORY } else { [IO.Path]::GetTempPath() }
$runPath = Join-Path $tempRoot ('tf-validation-' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $runPath)
$index = 0
foreach ($root in $roots) {
    if (-not (Test-Path -LiteralPath (Join-Path $root '.terraform.lock.hcl'))) { throw 'A stack is missing its provider lock.' }
    $env:TF_DATA_DIR = Join-Path $runPath ([string]$index)
    & terraform "-chdir=$root" init -backend=false -lockfile=readonly -input=false -no-color
    if ($LASTEXITCODE -ne 0) { throw 'Provider or module initialization failed.' }
    & terraform "-chdir=$root" validate -no-color
    if ($LASTEXITCODE -ne 0) { throw 'Terraform validation failed.' }
    $index++
}
