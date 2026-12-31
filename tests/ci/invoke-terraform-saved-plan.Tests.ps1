. (Join-Path $PSScriptRoot '..\..\scripts\ci\invoke-terraform-saved-plan.ps1')

Describe 'Protected saved-plan generation' {
    BeforeEach {
        $script:case=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'));[void](New-Item -ItemType Directory -Path $script:case)
        $script:root=Join-Path $script:case 'root';$script:private=Join-Path $script:case 'private'
        [void](New-Item -ItemType Directory -Path $script:root);[void](New-Item -ItemType Directory -Path $script:private)
        $script:plan=Join-Path $script:private 'plan.tfplan';$script:rendering=Join-Path $script:private 'plan.txt';$script:data=Join-Path $script:private 'data'
        $script:backend=@{account='terraformsaeheus2';container='tf-state-container';key='workloads/pilot.tfstate'}
        $script:listing=@{complete=$true;keys=@()};$script:commands=@();$script:overridesSeen=$false
        function global:terraform {
            $script:commands+=@($args -join ' ')
            if ($env:TF_CLI_ARGS -or $env:TF_CLI_ARGS_plan -or $env:TF_WORKSPACE) {$script:overridesSeen=$true}
            $global:LASTEXITCODE=0
            if ($args[0] -eq 'version') {return '{"terraform_version":"1.13.4"}'}
            if ($args -contains 'plan') {
                $out=@($args | Where-Object {$_ -like '-out=*'})[0].Substring(5)
                [IO.File]::WriteAllText($out,'saved plan fixture');return 'sensitive plan output'
            }
            if ($args -contains 'show') {return 'protected readable plan'}
        }
    }
    AfterEach {Remove-Item Function:\terraform -ErrorAction SilentlyContinue}
    It 'generates and retains a private plan and rendering with the existing backend' {
        $old=$env:TF_CLI_ARGS_plan
        try {
            $env:TF_CLI_ARGS_plan='-destroy'
            Invoke-TerraformSavedPlan -Root $script:root -PlanPath $script:plan -RenderingPath $script:rendering -DataDirectory $script:data -Backend $script:backend -Stack 'pilot' -Assignments @() -Listing $script:listing -Mode new
            Test-Path -LiteralPath $script:plan | Should Be $true
            (Get-Content -Raw -LiteralPath $script:rendering).Trim() | Should Be 'protected readable plan'
            $script:overridesSeen | Should Be $false
            $env:TF_CLI_ARGS_plan | Should Be '-destroy'
            @($script:commands | Where-Object {$_ -match ' init ' -and $_ -match 'resource_group_name=terraform-foundation-rg' -and $_ -match 'storage_account_name=terraformsaeheus2' -and $_ -match 'container_name=tf-state-container' -and $_ -match 'key=workloads/pilot.tfstate'}).Count | Should Be 1
            @($script:commands | Where-Object {$_ -match ' apply '}).Count | Should Be 0
        } finally {if($null -eq $old){Remove-Item Env:TF_CLI_ARGS_plan -ErrorAction SilentlyContinue}else{$env:TF_CLI_ARGS_plan=$old}}
    }
    It 'rejects collisions and existing output before invoking Terraform' {
        $script:listing.keys=@('workloads/pilot.tfstate')
        $blocked=$false;try {Invoke-TerraformSavedPlan -Root $script:root -PlanPath $script:plan -RenderingPath $script:rendering -DataDirectory $script:data -Backend $script:backend -Stack 'pilot' -Assignments @() -Listing $script:listing -Mode new} catch {$blocked=$true}
        $blocked | Should Be $true;$script:commands.Count | Should Be 0
        $script:listing.keys=@();[IO.File]::WriteAllText($script:plan,'existing')
        $blocked=$false;try {Invoke-TerraformSavedPlan -Root $script:root -PlanPath $script:plan -RenderingPath $script:rendering -DataDirectory $script:data -Backend $script:backend -Stack 'pilot' -Assignments @() -Listing $script:listing -Mode new} catch {$blocked=$true}
        $blocked | Should Be $true;$script:commands.Count | Should Be 0
        [IO.File]::ReadAllText($script:plan) | Should Be 'existing'
    }
    It 'cleans up its own partial outputs if planning fails' {
        function global:terraform {
            if ($args[0] -eq 'version') {$global:LASTEXITCODE=0;return '{"terraform_version":"1.13.4"}'}
            if ($args -contains 'plan') {$global:LASTEXITCODE=1;return 'synthetic failure'}
            $global:LASTEXITCODE=0
        }
        $blocked=$false;try {Invoke-TerraformSavedPlan -Root $script:root -PlanPath $script:plan -RenderingPath $script:rendering -DataDirectory $script:data -Backend $script:backend -Stack 'pilot' -Assignments @() -Listing $script:listing -Mode new} catch {$blocked=$true}
        $blocked | Should Be $true
        Test-Path -LiteralPath $script:plan | Should Be $false
        Test-Path -LiteralPath $script:rendering | Should Be $false
        Test-Path -LiteralPath $script:data | Should Be $false
    }
    It 'rejects a plan output inside the configuration root' {
        $inside=Join-Path $script:root 'plan.tfplan';$blocked=$false
        try {Invoke-TerraformSavedPlan -Root $script:root -PlanPath $inside -RenderingPath $script:rendering -DataDirectory $script:data -Backend $script:backend -Stack 'pilot' -Assignments @() -Listing $script:listing -Mode new} catch {$blocked=$true}
        $blocked | Should Be $true;$script:commands.Count | Should Be 0
    }
}
