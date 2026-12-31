. (Join-Path $PSScriptRoot '..\..\scripts\ci\inspect-dashboard-providers.ps1')
. (Join-Path $PSScriptRoot 'fixtures\legacy-dashboard.ps1')

Describe 'Dashboard provider inspection' {
    BeforeEach {
        $script:root=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'));[void](New-Item -ItemType Directory -Path $script:root)
        New-LegacyDashboardFixture -Destination $script:root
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
    It 'inspects an explicitly hash-bound AzureRM export without Azure credentials' {
        Get-ChildItem -LiteralPath $script:root -Force | Remove-Item -Force
        $source=Join-Path $PSScriptRoot '..\..\stacks\resource-groups\dashboards';$hashes=@{}
        foreach($file in @('main.tf','variables.tf','versions.tf','imports.tf','.terraform.lock.hcl','dashboard-properties.json')){
            Copy-Item -LiteralPath (Join-Path $source $file) -Destination (Join-Path $script:root $file)
            $hashes[$file]=(Get-FileHash (Join-Path $script:root $file) -Algorithm SHA256).Hash.ToLowerInvariant()
        }
        (Invoke-DashboardProviderInspection -Root $script:root -ScratchRoot $TestDrive -ExportSourceHashes $hashes).allowed | Should Be $true
        [IO.File]::AppendAllText((Join-Path $script:root 'dashboard-properties.json'),' ')
        (Invoke-DashboardProviderInspection -Root $script:root -ScratchRoot $TestDrive -ExportSourceHashes $hashes).allowed | Should Be $false
    }
}
