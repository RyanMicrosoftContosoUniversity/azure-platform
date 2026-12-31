$path = Join-Path $PSScriptRoot '..\..\scripts\ci\test-provider-dependencies.ps1'
if (Test-Path $path) { . $path }

Describe 'Transitive provider review' {
    It 'accepts a complete AzAPI-only module dependency graph' {
        $graph=@{ complete=$true; providers=@('registry.terraform.io/azure/azapi'); modules=@(@{name='root';children=@('module')},@{name='module';children=@()}) }
        (Test-ProviderDependencies -Graph $graph).allowed | Should Be $true
    }
    It 'requires explicit approval for transitive AzureRM and rejects incomplete evidence' {
        $graph=@{ complete=$true; providers=@('registry.terraform.io/azure/azapi','registry.terraform.io/hashicorp/azurerm'); modules=@(@{name='root';children=@('module')},@{name='module';children=@()}) }
        (Test-ProviderDependencies -Graph $graph).allowed | Should Be $false
        (Test-ProviderDependencies -Graph $graph -AzureRmApproved).allowed | Should Be $true
        (Test-ProviderDependencies -Graph @{complete=$false;providers=@();modules=@()}).allowed | Should Be $false
    }
    It 'rejects unknown providers and missing or disconnected module evidence' {
        $graph=@{complete=$true;providers=@('registry.terraform.io/hashicorp/random');modules=@(@{name='root';children=@()})}
        (Test-ProviderDependencies -Graph $graph).allowed | Should Be $false
        $graph.providers=@('registry.terraform.io/azure/azapi');$graph.modules=@(@{name='root';children=@('missing')})
        (Test-ProviderDependencies -Graph $graph).allowed | Should Be $false
        $graph.modules=@(@{name='root';children=@()},@{name='orphan';children=@()})
        (Test-ProviderDependencies -Graph $graph).allowed | Should Be $false
    }
    It 'extracts transitive provider requirements and does not mistake a backend for a provider' {
        $tree=[char]0x2514; $bar=[char]0x2500
        $report="Providers required by configuration:`n.`n$tree$bar$bar module.child`n    $tree$bar$bar provider[registry.terraform.io/hashicorp/azurerm] >= 3.0`n"
        $parsed=ConvertFrom-TerraformProviderReport -Report $report -ExitCode 0
        $parsed.complete | Should Be $true
        @($parsed.providers).Count | Should Be 1
        (Test-TerraformProviderReport -Report $report -ExitCode 0).allowed | Should Be $false
        (Test-TerraformProviderReport -Report $report -ExitCode 0 -AzureRmApproved).allowed | Should Be $true
    }
    It 'rejects partial, unexpected and state-bearing provider reports' {
        foreach($report in @('', "Providers required by configuration:`n.`nUnexpected output", "Providers required by configuration:`n.`nProviders required by state:`nprovider[registry.terraform.io/azure/azapi]")) {
            (Test-TerraformProviderReport -Report $report -ExitCode 0).allowed | Should Be $false
        }
        (Test-TerraformProviderReport -Report "Providers required by configuration:`n." -ExitCode 1).allowed | Should Be $false
    }
    It 'refuses a remote or unknown inspection backend before calling Terraform' {
        $root=Join-Path $TestDrive 'inspection-root';$data=Join-Path $TestDrive 'inspection-data'
        [void](New-Item -ItemType Directory -Path $root -Force);[void](New-Item -ItemType Directory -Path $data -Force)
        [IO.File]::WriteAllText((Join-Path $data 'terraform.tfstate'), '{"version":3,"backend":{"type":"azurerm","config":{}}}')
        (Invoke-TerraformProviderInspection -Root $root -DataDirectory $data -ScratchRoot $TestDrive).allowed | Should Be $false
        [IO.File]::WriteAllText((Join-Path $data 'terraform.tfstate'), '{"version":3,"backend":{"type":"local","config":{"path":"outside.tfstate"}}}')
        (Invoke-TerraformProviderInspection -Root $root -DataDirectory $data -ScratchRoot $TestDrive).allowed | Should Be $false
    }
    It 'inspects an isolated local configuration and refuses local state' {
        $root=Join-Path $TestDrive 'local-root';$data=Join-Path $TestDrive 'local-data'
        [void](New-Item -ItemType Directory -Path $root -Force)
        [IO.File]::WriteAllText((Join-Path $root 'main.tf'), "terraform {`n  backend `"local`" {}`n}`n")
        $old=$env:TF_DATA_DIR
        try {
            $env:TF_DATA_DIR=$data
            & terraform "-chdir=$root" init -input=false -no-color | Out-Null
            if($LASTEXITCODE -ne 0) { throw 'Fixture initialization failed.' }
        } finally { if($null -eq $old) {Remove-Item Env:TF_DATA_DIR -ErrorAction SilentlyContinue} else {$env:TF_DATA_DIR=$old} }
        (Invoke-TerraformProviderInspection -Root $root -DataDirectory $data -ScratchRoot $TestDrive).allowed | Should Be $true
        [IO.File]::WriteAllText((Join-Path $root 'terraform.tfstate'), '{}')
        (Invoke-TerraformProviderInspection -Root $root -DataDirectory $data -ScratchRoot $TestDrive).allowed | Should Be $false
    }
}
