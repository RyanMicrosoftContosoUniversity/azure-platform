Describe 'Dashboard stack with mocked provider' {
    It 'keeps Data Factory external, detects dashboard changes, and guards group deletion' {
        $root = Join-Path $TestDrive 'dashboard'
        $data = Join-Path $TestDrive 'terraform-data'
        [void](New-Item -ItemType Directory -Path $root -Force)
        $source = Join-Path $PSScriptRoot '..\..\stacks\resource-groups\dashboards'
        foreach ($file in @('main.tf','variables.tf','versions.tf','.terraform.lock.hcl')) {
            Copy-Item -LiteralPath (Join-Path $source $file) -Destination (Join-Path $root $file)
        }
        foreach ($file in @('dashboard-input.json','dashboard-changed.json','dashboard.tftest.hcl')) {
            Copy-Item -LiteralPath (Join-Path $PSScriptRoot "fixtures\$file") -Destination (Join-Path $root $file)
        }
        $saved=@(Get-ChildItem Env: | Where-Object { $_.Name -match '^(ARM_|AZURE_|TF_VAR_|TF_CLI_ARGS|TF_DATA_DIR$|TF_WORKSPACE$|SYSTEM_ACCESSTOKEN$)' })
        try {
            foreach($item in $saved) { Remove-Item -LiteralPath "Env:$($item.Name)" }
            $env:TF_DATA_DIR=$data
            $output=@(& terraform "-chdir=$root" test -json -verbose 2>&1)
            $events=@($output | ForEach-Object { try { $_ | ConvertFrom-Json -ErrorAction Stop } catch {} })
            $missing=@($events | Where-Object { $_.type -eq 'diagnostic' -and $_.diagnostic.summary -match 'no package.*cached' }).Count -gt 0
            if ($missing) {
                & terraform "-chdir=$root" init -backend=false -input=false -lockfile=readonly -no-color | Out-Null
                if ($LASTEXITCODE -ne 0) { throw 'Mock fixture provider initialization failed.' }
                $output=@(& terraform "-chdir=$root" test -json -verbose 2>&1)
                $events=@($output | ForEach-Object { try { $_ | ConvertFrom-Json -ErrorAction Stop } catch {} })
            }
            $exitCode=$LASTEXITCODE
            $runs=@($events | Where-Object { $_.type -eq 'test_run' -and $_.test_run.progress -eq 'complete' })
            @($runs | Where-Object { $_.test_run.status -eq 'pass' }).Count | Should Be 3
            $plan=@($events | Where-Object { $_.type -eq 'test_plan' })
            $plan.Count | Should Be 2
            $preview=@($plan[0].test_plan.resource_changes)
            @($preview | Where-Object { $_.address -eq 'azurerm_portal_dashboard.dashboard' -and ($_.change.actions -join ',') -eq 'create' }).Count | Should Be 1
            @($preview | Where-Object { $_.address -eq 'azurerm_resource_group.resource_group' -and ($_.change.actions -join ',') -eq 'create' }).Count | Should Be 1
            $preview.Count | Should Be 2
            $changes=@($plan[1].test_plan.resource_changes)
            @($changes | Where-Object { $_.address -eq 'azurerm_portal_dashboard.dashboard' -and ($_.change.actions -join ',') -eq 'update' }).Count | Should Be 1
            @($changes | Where-Object { $_.address -eq 'azurerm_resource_group.resource_group' -and ($_.change.actions -join ',') -eq 'no-op' }).Count | Should Be 1
            $changes.Count | Should Be 2
            $exitCode | Should Not Be 0
            $diagnostics=@($events | Where-Object { $_.type -eq 'diagnostic' -and $_.diagnostic.severity -eq 'error' })
            $diagnostics.Count | Should Be 1
            $diagnostics[0].diagnostic.summary | Should Be 'Instance cannot be destroyed'
        } finally {
            Get-ChildItem Env: | Where-Object { $_.Name -match '^(ARM_|AZURE_|TF_VAR_|TF_CLI_ARGS|TF_DATA_DIR$|TF_WORKSPACE$|SYSTEM_ACCESSTOKEN$)' } | ForEach-Object { Remove-Item -LiteralPath "Env:$($_.Name)" }
            foreach($item in $saved) { Set-Item -LiteralPath "Env:$($item.Name)" -Value $item.Value }
        }
    }
}
