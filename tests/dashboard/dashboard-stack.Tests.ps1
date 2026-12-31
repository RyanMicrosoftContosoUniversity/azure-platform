Describe 'Dashboard stack with mocked provider' {
    It 'keeps Data Factory external, detects dashboard changes, and prevents teardown' {
        $root = Join-Path $TestDrive 'dashboard'
        $data = Join-Path $TestDrive 'terraform-data'
        [void](New-Item -ItemType Directory -Path $root -Force)
        $source = Join-Path $PSScriptRoot '..\..\stacks\resource-groups\dashboards'
        Remove-Item Function:\terraform,Function:\az -ErrorAction SilentlyContinue
        foreach ($file in @('main.tf','variables.tf','versions.tf','.terraform.lock.hcl','dashboard-properties.json')) {
            Copy-Item -LiteralPath (Join-Path $source $file) -Destination (Join-Path $root $file)
        }

        foreach ($file in @('dashboard.tftest.hcl')) {
            Copy-Item -LiteralPath (Join-Path $PSScriptRoot "fixtures\$file") -Destination (Join-Path $root $file)
        }
        $saved=@(Get-ChildItem Env: | Where-Object { $_.Name -match '^(ARM_|AZURE_|TF_VAR_|TF_CLI_ARGS|TF_DATA_DIR$|TF_WORKSPACE$|SYSTEM_ACCESSTOKEN$)' })
        try {
            foreach($item in $saved) { Remove-Item -LiteralPath "Env:$($item.Name)" }
            $env:TF_DATA_DIR=$data
            & terraform "-chdir=$root" init -backend=false -input=false -lockfile=readonly -no-color | Out-Null
            if ($LASTEXITCODE -ne 0) { throw 'Mock fixture provider initialization failed.' }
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
            $exitCode | Should Be 1
            $guardErrors=@($events | Where-Object { $_.type -eq 'diagnostic' -and $_.diagnostic.severity -eq 'error' -and $_.diagnostic.detail -match 'prevent_destroy' })
            $guardErrors.Count | Should Be 1
        } finally {
            Get-ChildItem Env: | Where-Object { $_.Name -match '^(ARM_|AZURE_|TF_VAR_|TF_CLI_ARGS|TF_DATA_DIR$|TF_WORKSPACE$|SYSTEM_ACCESSTOKEN$)' } | ForEach-Object { Remove-Item -LiteralPath "Env:$($_.Name)" }
            foreach($item in $saved) { Set-Item -LiteralPath "Env:$($item.Name)" -Value $item.Value }
        }
    }

    Describe 'Fresh dashboard export alignment' {
        It 'retains exact addresses, placeholders and resource-group deletion protection' {
            $source = Join-Path $PSScriptRoot '..\..\stacks\resource-groups\dashboards'
            $main = Get-Content -Raw -LiteralPath (Join-Path $source 'main.tf')
            $imports = Get-Content -Raw -LiteralPath (Join-Path $source 'imports.tf')
            $properties = Get-Content -Raw -LiteralPath (Join-Path $source 'dashboard-properties.json')
            $main | Should Match 'name\s+= "7618d74a-144e-4c58-a008-468223e78176"'
            $main | Should Match 'prevent_destroy = true'
            $imports | Should Match '/subscriptions/\$\{var\.subscription_id\}/resourceGroups/dashboards'
            $imports | Should Match 'Microsoft\.Portal/dashboards/7618d74a-144e-4c58-a008-468223e78176'
            $properties | Should Match '__DATA_FACTORY_RESOURCE_ID__'
            $properties | Should Match '__DATA_FACTORY_NAME__'
        }
    }
}
