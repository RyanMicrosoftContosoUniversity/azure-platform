. (Join-Path $PSScriptRoot '..\..\scripts\ci\inspect-dashboard-providers.ps1')

Describe 'Dashboard provider inspection' {
    BeforeEach {
        $script:root=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'));[void](New-Item -ItemType Directory -Path $script:root)
        $source=Join-Path $PSScriptRoot '..\..\stacks\resource-groups\dashboards'
        foreach($file in @('main.tf','variables.tf','versions.tf','imports.tf','.terraform.lock.hcl')){Copy-Item -LiteralPath (Join-Path $source $file) -Destination (Join-Path $script:root $file)}
    }
    It 'inspects the pinned provider graph with a local backend and no Azure credentials' {
        $old=$env:TF_CLI_ARGS_init
        try {
            $env:TF_CLI_ARGS_init='-invalid-unsafe-override'
            (Invoke-DashboardProviderInspection -Root $script:root -ScratchRoot $TestDrive).allowed | Should Be $true
            $env:TF_CLI_ARGS_init | Should Be '-invalid-unsafe-override'
            @(Get-ChildItem -LiteralPath $TestDrive -Filter 'provider-review-*').Count | Should Be 0
        } finally {if($null -eq $old){Remove-Item Env:TF_CLI_ARGS_init -ErrorAction SilentlyContinue}else{$env:TF_CLI_ARGS_init=$old}}
    }
    It 'blocks modified source before executing Terraform' {
        [IO.File]::AppendAllText((Join-Path $script:root 'main.tf'),"`n# changed")
        $script:invoked=$false
        function global:terraform {$script:invoked=$true;$global:LASTEXITCODE=1}
        try {
            (Invoke-DashboardProviderInspection -Root $script:root -ScratchRoot $TestDrive).allowed | Should Be $false
            $script:invoked | Should Be $false
        } finally {Remove-Item Function:\terraform -ErrorAction SilentlyContinue}
    }
}
