. (Join-Path $PSScriptRoot '..\..\scripts\ci\get-recreation-preview.ps1')
. (Join-Path $PSScriptRoot '..\..\scripts\ci\test-approved-plan.ps1')

Describe 'Isolated recreation preview' {
    BeforeEach {
        $script:source=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        [void](New-Item -ItemType Directory -Path $script:source)
        $original=Join-Path $PSScriptRoot '..\..\stacks\resource-groups\dashboards'
        foreach($file in @('main.tf','variables.tf','.terraform.lock.hcl')) {Copy-Item -LiteralPath (Join-Path $original $file) -Destination (Join-Path $script:source $file)}
    }
    It 'plans creation with synthetic inputs and excludes source imports without Azure access' {
        [IO.File]::WriteAllText((Join-Path $script:source 'imports.tf'),'this is deliberately invalid HCL')
        $old=$env:TF_CLI_ARGS_test
        try {
            $env:TF_CLI_ARGS_test='-invalid-unsafe-override'
            $result=Get-RecreationPreview -SourceRoot $script:source
            $result.available | Should Be $true
            $result.artifactKind | Should Be 'preview'
            $result.createCount | Should Be 2
            $env:TF_CLI_ARGS_test | Should Be '-invalid-unsafe-override'
            $result.PSObject.Properties.Name -contains 'planPath' | Should Be $false
            (Test-ApprovedPlan -PlanPath 'missing' -RenderingPath 'missing' -PlanMetadata $result -Approval $result -Evidence $result -RequiredBranch 'develop').allowed | Should Be $false
        } finally {if($null -eq $old){Remove-Item Env:TF_CLI_ARGS_test -ErrorAction SilentlyContinue}else{$env:TF_CLI_ARGS_test=$old}}
    }
    It 'reports unavailable rather than executing altered or missing source' {
        [IO.File]::AppendAllText((Join-Path $script:source 'main.tf'),"`n# changed")
        (Get-RecreationPreview -SourceRoot $script:source).available | Should Be $false
        Remove-Item -LiteralPath (Join-Path $script:source 'variables.tf')
        (Get-RecreationPreview -SourceRoot $script:source).available | Should Be $false
    }
    It 'does not accept private input paths' {
        $blocked=$false
        try {Get-RecreationPreview -SourceRoot $script:source -DashboardTemplatePath 'private-template.json' | Out-Null} catch {$blocked=$true}
        $blocked | Should Be $true
    }
    It 'uses only a local mocked plan and strips inherited Azure credentials' {
        $script:commands=@();$script:isolated=$false
        function global:terraform {
            $script:commands+=@($args -join ' ')
            $global:LASTEXITCODE=0
            if ($args[0] -eq 'version') { return '{"terraform_version":"1.13.4"}' }
            $root=([string]$args[0]).Substring(7)
            $version=Get-Content -Raw -LiteralPath (Join-Path $root 'versions.tf')
            $test=Get-Content -Raw -LiteralPath (Join-Path $root 'preview.tftest.hcl')
            $script:isolated=($env:ARM_CLIENT_SECRET -eq $null -and $env:AZURE_CLIENT_SECRET -eq $null -and
                -not (Test-Path -LiteralPath (Join-Path $root 'imports.tf')) -and
                $version -match 'backend "local"' -and $version -notmatch 'backend "azurerm"' -and
                $test -match 'mock_provider "azapi"' -and $test -match 'command = plan' -and $test -notmatch 'command = apply')
            '{"type":"test_run","test_run":{"progress":"complete","status":"pass"}}'
            '{"type":"test_plan","test_plan":{"resource_changes":[{"address":"azapi_resource.dashboard","mode":"managed","change":{"actions":["create"]}},{"address":"azapi_resource.resource_group","mode":"managed","change":{"actions":["create"]}}]}}'
        }
        $oldArm=$env:ARM_CLIENT_SECRET;$oldAzure=$env:AZURE_CLIENT_SECRET
        try {
            $env:ARM_CLIENT_SECRET='synthetic';$env:AZURE_CLIENT_SECRET='synthetic'
            (Get-RecreationPreview -SourceRoot $script:source).available | Should Be $true
            $script:isolated | Should Be $true
            @($script:commands | Where-Object {$_ -match '(^| )apply( |$)'}).Count | Should Be 0
            $env:ARM_CLIENT_SECRET | Should Be 'synthetic';$env:AZURE_CLIENT_SECRET | Should Be 'synthetic'
        } finally {
            if($null -eq $oldArm){Remove-Item Env:ARM_CLIENT_SECRET -ErrorAction SilentlyContinue}else{$env:ARM_CLIENT_SECRET=$oldArm}
            if($null -eq $oldAzure){Remove-Item Env:AZURE_CLIENT_SECRET -ErrorAction SilentlyContinue}else{$env:AZURE_CLIENT_SECRET=$oldAzure}
            Remove-Item Function:\terraform -ErrorAction SilentlyContinue
        }
    }
}
