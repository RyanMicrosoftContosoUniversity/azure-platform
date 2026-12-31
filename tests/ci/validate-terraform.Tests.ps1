Describe 'Credential-free Terraform validation' {
    It 'clears inherited credentials and Terraform command overrides before invoking Terraform' {
        $root=Join-Path $TestDrive 'validation-repository'
        $stack=Join-Path $root 'stacks\sample'
        $temp=Join-Path $TestDrive 'agent-temp'
        [void](New-Item -ItemType Directory -Path $stack -Force)
        [void](New-Item -ItemType Directory -Path $temp -Force)
        [IO.File]::WriteAllText((Join-Path $stack 'main.tf'),'terraform {}')
        [IO.File]::WriteAllText((Join-Path $stack '.terraform.lock.hcl'),'')
        $names=@('ARM_CLIENT_SECRET','TF_TOKEN_app_terraform_io','TF_CLI_ARGS_init','TF_CLI_CONFIG_FILE','TF_WORKSPACE','TF_DATA_DIR','AGENT_TEMPDIRECTORY')
        $saved=@{};foreach($name in $names){$saved[$name]=[Environment]::GetEnvironmentVariable($name,'Process')}
        $global:TFValidationProbe=[System.Collections.Generic.List[object]]::new()
        function global:terraform {
            $global:TFValidationProbe.Add(@{args=@($args);secret=$env:ARM_CLIENT_SECRET;token=$env:TF_TOKEN_app_terraform_io;cli=$env:TF_CLI_ARGS_init;config=$env:TF_CLI_CONFIG_FILE;workspace=$env:TF_WORKSPACE;data=$env:TF_DATA_DIR})
            $global:LASTEXITCODE=0
            if ($args[0] -eq 'version') { '{"terraform_version":"1.13.4"}' }
        }

        try {
            foreach($name in $names){Set-Item -LiteralPath "Env:$name" -Value 'unsafe-inherited-value'}
            $env:AGENT_TEMPDIRECTORY=$temp
            & (Join-Path $PSScriptRoot '..\..\scripts\ci\validate-terraform.ps1') -RepositoryRoot $root
            $global:TFValidationProbe.Count | Should Be 4
            foreach($call in $global:TFValidationProbe) {
                foreach($key in @('secret','token','cli','config','workspace')) { ([string]::IsNullOrEmpty($call[$key])) | Should Be $true }
                ($call.data -eq 'unsafe-inherited-value') | Should Be $false
            }
            (@($global:TFValidationProbe[2].args) -contains '-backend=false') | Should Be $true
            (@($global:TFValidationProbe[2].args) -contains '-lockfile=readonly') | Should Be $true
        } finally {
            Remove-Item Function:\terraform -ErrorAction SilentlyContinue
            Remove-Variable TFValidationProbe -Scope Global -ErrorAction SilentlyContinue
            foreach($name in $names){if($null -eq $saved[$name]){Remove-Item -LiteralPath "Env:$name" -ErrorAction SilentlyContinue}else{Set-Item -LiteralPath "Env:$name" -Value $saved[$name]}}
        }
    }

    Describe 'Terraform validation pipeline installer' {
        BeforeAll {
            $pipeline = Get-Content -Raw (Join-Path $PSScriptRoot '..\..\pipelines\terraform-validation.yml')
            $template = Get-Content -Raw (Join-Path $PSScriptRoot '..\..\pipelines\templates\install-terraform.yml')
        }
        It 'installs through the shared template before the separate validation step' {
            $install = $pipeline.IndexOf('- template: templates/install-terraform.yml')
            $validate = $pipeline.IndexOf('scripts/ci/validate-terraform.ps1')
            $install | Should -BeGreaterOrEqual 0
            $validate | Should -BeGreaterThan $install
            $pipeline | Should -Not -Match 'Invoke-WebRequest|Get-FileHash|Expand-Archive|\$env:PATH'
            $pipeline | Should -Match '(?s)- template: templates/install-terraform.yml\s+- pwsh:'
            $pipeline | Should -Match "(?s)displayName: Credential-free Terraform validation\s+env:\s+SYSTEM_ACCESSTOKEN: ''"
            $template | Should -Match '##vso\[task\.prependpath\]\$directory'
        }
    }
}
