. (Join-Path $PSScriptRoot '..\..\scripts\ci\read-terraform-plan.ps1')

Describe 'Saved Terraform plan reader' {
    It 'reads an exact isolated local plan and rejects a different digest' {
        $root=Join-Path $TestDrive 'reader-root';$data=Join-Path $TestDrive 'reader-data'
        [void](New-Item -ItemType Directory -Path $root -Force)
        $fixture=@'
terraform {
  required_version = "= 1.13.4"
  backend "local" {}
}
resource "terraform_data" "fixture" {
  input = "synthetic"
}
'@
        [IO.File]::WriteAllText((Join-Path $root 'main.tf'),$fixture)
        $saved=@(Get-ChildItem Env: | Where-Object { $_.Name -match '^(ARM_|AZURE_|TF_VAR_|TF_CLI_ARGS|TF_DATA_DIR$|TF_WORKSPACE$|TF_CLI_CONFIG_FILE$)' })
        try {
            foreach($item in $saved){Remove-Item -LiteralPath "Env:$($item.Name)"}
            $env:TF_DATA_DIR=$data
            & terraform "-chdir=$root" init '-input=false' '-no-color' | Out-Null
            if($LASTEXITCODE -ne 0){throw 'Isolated fixture initialization failed.'}
            & terraform "-chdir=$root" plan '-input=false' '-no-color' '-out=fixture.tfplan' | Out-Null
            if($LASTEXITCODE -ne 0){throw 'Isolated fixture planning failed.'}
            $plan=Join-Path $root 'fixture.tfplan';$digest=(Get-FileHash -LiteralPath $plan -Algorithm SHA256).Hash.ToLowerInvariant()
            $env:TF_CLI_ARGS_show='-invalid-unsafe-override'
            $result=Read-TerraformPlan -Root $root -PlanPath $plan -ExpectedDigest $digest
            $result.complete | Should Be $true
            $env:TF_CLI_ARGS_show | Should Be '-invalid-unsafe-override'
            @($result.resource_changes | Where-Object { $_.address -eq 'terraform_data.fixture' -and ($_.change.actions -join ',') -eq 'create' }).Count | Should Be 1
            $failed=$false;try {Read-TerraformPlan -Root $root -PlanPath $plan -ExpectedDigest ('0'*64) | Out-Null} catch {$failed=$true}
            $failed | Should Be $true
        } finally {
            Get-ChildItem Env: | Where-Object { $_.Name -match '^(ARM_|AZURE_|TF_VAR_|TF_CLI_ARGS|TF_DATA_DIR$|TF_WORKSPACE$|TF_CLI_CONFIG_FILE$)' } | ForEach-Object {Remove-Item -LiteralPath "Env:$($_.Name)"}
            foreach($item in $saved){Set-Item -LiteralPath "Env:$($item.Name)" -Value $item.Value}
        }
    }
}
