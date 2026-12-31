. (Join-Path $PSScriptRoot '..\..\scripts\ci\invoke-dashboard-post-import.ps1')

Describe 'Dashboard post-import verification' {
    BeforeEach {
        $script:scratch=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'));[void](New-Item -ItemType Directory -Path $script:scratch)
        $root=Join-Path $script:scratch 'root';[void](New-Item -ItemType Directory -Path $root)
        $inputPath=Join-Path $script:scratch 'input.json';[IO.File]::WriteAllText($inputPath,'private input')
        $script:state=[pscustomobject]@{available=$true;exists=$true;stateKey='resource-groups/dashboards.tfstate';lineage='11111111-1111-1111-1111-111111111111';serial=3L;digest=('d'*64)}
        $script:pending=@{kind='pending';eventId='22222222-2222-2222-2222-222222222222';stack='dashboards';state='resource-groups/dashboards.tfstate';planDigest=('a'*64)}
        $script:parameters=@{Root=$root;ScratchRoot=$script:scratch;InputPath=$inputPath;InputDigest=(Get-FileHash $inputPath -Algorithm SHA256).Hash.ToLowerInvariant();SourceHashes=@{fixture='test'};Pending=$script:pending}
        $script:plan=@{format_version='1.2';terraform_version='1.13.4';complete=$true;errored=$false;applyable=$false;resource_changes=@(@{address='azurerm_resource_group.resource_group';mode='managed';change=@{actions=@('no-op')}},@{address='azurerm_portal_dashboard.dashboard';mode='managed';change=@{actions=@('no-op')}});output_changes=@{}}
        Mock Test-ReviewedDashboardSource {[pscustomobject]@{allowed=$true}}
        Mock Get-BackendStateFingerprint {$script:state}
        Mock Get-BackendKeyListing {[pscustomobject]@{complete=$true;keys=@('resource-groups/dashboards.tfstate')}}
        Mock Invoke-TerraformSavedPlan {[IO.File]::WriteAllText($PlanPath,'no-change-plan');[IO.File]::WriteAllText($RenderingPath,'rendering')}
        Mock Read-TerraformPlan {$script:plan}
    }
    It 'binds a no-change plan to the pending event and unchanged imported state' {
        $result=Invoke-DashboardPostImportVerification @script:parameters
        $result.verified | Should Be $true
        $result.eventId | Should Be $script:pending.eventId
        $result.importPlanDigest | Should Be $script:pending.planDigest
        $result.stateLineage | Should Be $script:state.lineage
        $result.importSerial | Should Be 3
        $result.noChangePlanDigest | Should Be (Get-FileHash $result.planPath -Algorithm SHA256).Hash.ToLowerInvariant()
        $result.verificationDigest | Should Be (Get-FileHash $result.verificationPath -Algorithm SHA256).Hash.ToLowerInvariant()
        $evidence=Get-Content -Raw -LiteralPath $result.verificationPath | ConvertFrom-Json
        $evidence.eventId | Should Be $script:pending.eventId
        $evidence.noChanges | Should Be $true
        Assert-MockCalled Get-BackendStateFingerprint -Times 2 -Exactly -Scope It
    }
    It 'blocks missing or changed state and malformed pending evidence' {
        Mock Get-BackendStateFingerprint {[pscustomobject]@{available=$true;exists=$false;stateKey='resource-groups/dashboards.tfstate'}}
        (Invoke-DashboardPostImportVerification @script:parameters).verified | Should Be $false
        Assert-MockCalled Invoke-TerraformSavedPlan -Times 0 -Exactly -Scope It
        $script:pending.planDigest='invalid'
        (Invoke-DashboardPostImportVerification @script:parameters).verified | Should Be $false
    }
    It 'blocks a non-no-change plan or a changed fingerprint' {
        $script:plan.resource_changes[0].change.actions=@('update')
        (Invoke-DashboardPostImportVerification @script:parameters).verified | Should Be $false
        $script:plan.resource_changes[0].change.actions=@('no-op')
        $script:reads=0
        Mock Get-BackendStateFingerprint {$script:reads++;if($script:reads -eq 2){$script:state.serial=4L};$script:state}
        (Invoke-DashboardPostImportVerification @script:parameters).verified | Should Be $false
    }
    It 'rejects changed private input before touching the backend' {
        [IO.File]::AppendAllText($script:parameters.InputPath,'tampered')
        (Invoke-DashboardPostImportVerification @script:parameters).verified | Should Be $false
        Assert-MockCalled Get-BackendStateFingerprint -Times 0 -Exactly -Scope It
    }
    It 'rejects a pending event changed while the plan is generated' {
        Mock Read-TerraformPlan {$script:pending.planDigest='b'*64;$script:plan}
        (Invoke-DashboardPostImportVerification @script:parameters).verified | Should Be $false
    }
    It 'rejects unexpected managed resources even when they have no changes' {
        $script:plan.resource_changes+=@{address='azurerm_resource_group.extra';mode='managed';change=@{actions=@('no-op')}}
        (Invoke-DashboardPostImportVerification @script:parameters).verified | Should Be $false
    }
    It 'reads the saved plan using its isolated provider directory and restores caller settings' {
        $original=$env:TF_DATA_DIR
        try {
            $env:TF_DATA_DIR='caller-fixture'
            Mock Read-TerraformPlan {
                $expected=Join-Path (Split-Path -Parent $PlanPath) 'terraform-data'
                if($env:TF_DATA_DIR -cne $expected -or $env:TF_CLI_CONFIG_FILE -cne (Join-Path $expected 'terraform.rc')) {throw 'Wrong provider context'}
                $script:plan
            }
            (Invoke-DashboardPostImportVerification @script:parameters).verified | Should Be $true
            $env:TF_DATA_DIR | Should Be 'caller-fixture'
        } finally {
            if($null -eq $original){Remove-Item Env:TF_DATA_DIR -ErrorAction SilentlyContinue}else{$env:TF_DATA_DIR=$original}
        }
    }
}
