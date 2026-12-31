. (Join-Path $PSScriptRoot '..\..\scripts\ci\invoke-observed-plan.ps1')

Describe 'Plan-time freshness baseline' {
    BeforeEach {
        $case=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'));[void](New-Item -ItemType Directory -Path $case)
        $script:planFile=Join-Path $case 'new.tfplan';$script:baselineFile=Join-Path $case 'baseline.json'
        $script:resource='/subscriptions/s/resourceGroups/rg/providers/Example/things/a'
        $script:observation=@{complete=$true;stateKey='workload/state.tfstate';stateExists=$true;stateLineage='11111111-1111-1111-1111-111111111111';stateSerial=7;stateDigest=('d'*64);resources=@(@{id=$script:resource;apiVersion='2024-01-01';digest=('e'*64)})}
        $script:plan=@{resource_changes=@(@{mode='managed';change=@{actions=@('update');before=@{id=$script:resource}}})}
        $script:steps=[System.Collections.Generic.List[string]]::new()
        $script:observe={ $script:steps.Add('observe');$script:observation }
        $script:generate={param($path) $script:steps.Add('plan');[IO.File]::WriteAllText($path,'plan');$true}
        Mock Read-TerraformPlan {$script:plan}
    }

    It 'records a baseline only when observations bracket the exact saved plan' {
        Invoke-ObservedPlan -Root $TestDrive -PlanPath $script:planFile -BaselinePath $script:baselineFile -StateKey 'workload/state.tfstate' -Observe $script:observe -Generate $script:generate
        ($script:steps -join ',') | Should Be 'observe,plan,observe'
        $baseline=Get-Content -Raw -LiteralPath $script:baselineFile | ConvertFrom-Json
        $baseline.planDigest | Should Be ((Get-FileHash -LiteralPath $script:planFile -Algorithm SHA256).Hash.ToLowerInvariant())
        $baseline.resources[0].id | Should Be $script:resource
    }
    It 'fails closed when state, resource observations or coverage change' {
        foreach($scenario in @('state','resource','coverage')) {
            if(Test-Path -LiteralPath $script:planFile){Remove-Item -LiteralPath $script:planFile}
            $script:n=0
            $observe={ $script:n++;$v=$script:observation.Clone();$v.resources=@($script:observation.resources | ForEach-Object {$_.Clone()});if($script:n -eq 2){switch($scenario){'state' {$v.stateSerial=8} 'resource' {$v.resources[0].digest=('f'*64)} 'coverage' {$v.resources=@()}}};$v }
            $blocked=$false;try {Invoke-ObservedPlan -Root $TestDrive -PlanPath $script:planFile -BaselinePath $script:baselineFile -StateKey 'workload/state.tfstate' -Observe $observe -Generate $script:generate} catch {$blocked=$true}
            $blocked | Should Be $true
            Test-Path -LiteralPath $script:baselineFile | Should Be $false
        }
    }
    It 'rejects incomplete or omitted planned-resource observations and existing output' {
        $script:observation.resources=@()
        $blocked=$false;try {Invoke-ObservedPlan -Root $TestDrive -PlanPath $script:planFile -BaselinePath $script:baselineFile -StateKey 'workload/state.tfstate' -Observe $script:observe -Generate $script:generate} catch {$blocked=$true}
        $blocked | Should Be $true
        Test-Path -LiteralPath $script:baselineFile | Should Be $false
        $script:steps.Clear();$blocked=$false
        try {Invoke-ObservedPlan -Root $TestDrive -PlanPath $script:planFile -BaselinePath $script:baselineFile -StateKey 'workload/state.tfstate' -Observe $script:observe -Generate $script:generate} catch {$blocked=$true}
        $blocked | Should Be $true
        $script:steps.Count | Should Be 0
    }
    It 'does not retain a baseline for failed generation or a substituted plan' {
        $fail={param($path) $false};$blocked=$false
        try {Invoke-ObservedPlan -Root $TestDrive -PlanPath $script:planFile -BaselinePath $script:baselineFile -StateKey 'workload/state.tfstate' -Observe $script:observe -Generate $fail} catch {$blocked=$true}
        $blocked | Should Be $true
        Test-Path -LiteralPath $script:baselineFile | Should Be $false
        $script:n=0
        $observe={ $script:n++;if($script:n -eq 2){[IO.File]::WriteAllText($script:planFile,'changed')};$script:observation }
        $blocked=$false;try {Invoke-ObservedPlan -Root $TestDrive -PlanPath $script:planFile -BaselinePath $script:baselineFile -StateKey 'workload/state.tfstate' -Observe $observe -Generate $script:generate} catch {$blocked=$true}
        $blocked | Should Be $true
        Test-Path -LiteralPath $script:baselineFile | Should Be $false
    }
}

Describe 'Observed isolated Terraform plan' {
    It 'writes a baseline for a real local plan without Azure credentials or backend access' {
        $root=Join-Path $TestDrive 'real-root';$data=Join-Path $TestDrive 'real-data';[void](New-Item -ItemType Directory -Path $root -Force)
        [IO.File]::WriteAllText((Join-Path $root 'main.tf'),"terraform {`n  required_version = `"= 1.13.4`"`n  backend `"local`" {}`n}`nresource `"terraform_data`" `"fixture`" {`n  input = `"synthetic`"`n}`n")
        $saved=@(Get-ChildItem Env: | Where-Object { $_.Name -match '^(ARM_|AZURE_|TF_VAR_|TF_CLI_ARGS|TF_DATA_DIR$|TF_WORKSPACE$|TF_CLI_CONFIG_FILE$)' })
        try {
            foreach($item in $saved){Remove-Item -LiteralPath "Env:$($item.Name)"};$env:TF_DATA_DIR=$data
            & terraform "-chdir=$root" init '-input=false' '-no-color' | Out-Null
            if($LASTEXITCODE -ne 0){throw 'Isolated initialization failed.'}
            $plan=Join-Path $TestDrive 'real-plan.tfplan';$baseline=Join-Path $TestDrive 'real-baseline.json'
            $observe={@{complete=$true;stateKey='fixture/state.tfstate';stateExists=$false;stateLineage=$null;stateSerial=$null;stateDigest=$null;resources=@()}}
            $generate={param($path) & terraform "-chdir=$root" plan '-input=false' '-no-color' "-out=$path" | Out-Null;($LASTEXITCODE -eq 0)}
            Invoke-ObservedPlan -Root $root -PlanPath $plan -BaselinePath $baseline -StateKey 'fixture/state.tfstate' -Observe $observe -Generate $generate
            $savedBaseline=Get-Content -Raw -LiteralPath $baseline | ConvertFrom-Json
            $savedBaseline.planDigest | Should Be ((Get-FileHash -LiteralPath $plan -Algorithm SHA256).Hash.ToLowerInvariant())
        } finally {
            Get-ChildItem Env: | Where-Object { $_.Name -match '^(ARM_|AZURE_|TF_VAR_|TF_CLI_ARGS|TF_DATA_DIR$|TF_WORKSPACE$|TF_CLI_CONFIG_FILE$)' } | ForEach-Object {Remove-Item -LiteralPath "Env:$($_.Name)"}
            foreach($item in $saved){Set-Item -LiteralPath "Env:$($item.Name)" -Value $item.Value}
        }
    }
}
