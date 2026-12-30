. (Join-Path $PSScriptRoot '..\..\scripts\ci\test-deployment-preflight.ps1')
. (Join-Path $PSScriptRoot '..\..\scripts\ci\invoke-workload-deployment.ps1')

Describe 'Composed deployment preflight' {
    BeforeEach {
        $script:planFile=Join-Path $TestDrive 'approved.tfplan'
        $script:rendering=Join-Path $TestDrive 'approved.txt'
        [IO.File]::WriteAllText($script:planFile,'approved plan fixture')
        [IO.File]::WriteAllText($script:rendering,'approved rendering fixture')
        $digest=(Get-FileHash $script:planFile -Algorithm SHA256).Hash.ToLowerInvariant()
        $renderDigest=(Get-FileHash $script:rendering -Algorithm SHA256).Hash.ToLowerInvariant()
        $metadata=@{artifactKind='deployable';digest=$digest;renderingDigest=$renderDigest;runId='42';prId='5';commit=('a'*40);tree=('b'*40);stack='workload';environment='production';state='workload/state.tfstate';inputIdentity='input';inputDigest=('c'*64);context='context';artifactLocation='protected/run-42'}
        $approval=$metadata.Clone();$approval.authenticated=$true;$approval.approved=$true;$approval.revoked=$false;$approval.reviewer='reviewer'
        $merge=@{artifactKind='deployable';authenticated=$true;merged=$true;fresh=$true;runId='42';prId='5';stack='workload';targetBranch='develop';prCommit=('a'*40);promotedTree=('b'*40);state='workload/state.tfstate';environment='production';inputIdentity='input';inputDigest=('c'*64);context='context';artifactLocation='protected/run-42'}
        $state=@{available=$true;stateKey='workload/state.tfstate';exists=$true;lineage='11111111-1111-1111-1111-111111111111';serial=7;digest=('d'*64)}
        $baseline=@{planDigest=$digest;stateKey=$state.stateKey;stateExists=$true;stateLineage=$state.lineage;stateSerial=7;stateDigest=$state.digest;resources=@()}
        $observation=$baseline.Clone();$observation.complete=$true
        $script:id='/subscriptions/s/resourceGroups/rg/providers/Example/things/a'
        $script:record=@{id=$script:id;owner='workload';classification='verified';protected=$false}
        $baseline.resources=@(@{id=$script:id;apiVersion='2024-01-01';digest=('e'*64)})
        $observation.resources=@($baseline.resources)
        $script:plan=@{resource_changes=@(@{address='azapi_resource.example';mode='managed';change=@{actions=@('update');before=@{id=$script:id};after=@{id=$script:id}}})}
        $script:ctx=@{scopeKind='workload';terraformRoot=$TestDrive;planPath=$script:planFile;renderingPath=$script:rendering;metadata=$metadata;approval=$approval;merge=$merge;requiredBranch='develop';baseline=$baseline;observation=$observation;state=$state;store=@{available=$true;integrityValid=$true;events=@()};ownershipComplete=$true;ownershipRecords=@($script:record);affectedTelemetry=$false;import=$false}
        $script:ctx.baselinePath=Join-Path $TestDrive 'approved-baseline.json'
        $script:bindBaseline={
            [IO.File]::WriteAllText($script:ctx.baselinePath,(ConvertTo-Json -InputObject $script:ctx.baseline -Depth 20 -Compress))
            $digest=(Get-FileHash -LiteralPath $script:ctx.baselinePath -Algorithm SHA256).Hash.ToLowerInvariant()
            $script:ctx.metadata.baselineDigest=$digest;$script:ctx.approval.baselineDigest=$digest
        }
        & $script:bindBaseline
        Mock Read-TerraformPlan { $script:plan }
    }
    It 'allows the approved workload only when every composed gate passes' {
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $true
    }
    It 'uses the saved-plan reader with the approved digest by default' {
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $true
        Assert-MockCalled Read-TerraformPlan -Times 1 -Exactly -Scope It -ParameterFilter { $PlanPath -eq $script:planFile -and $ExpectedDigest -eq $script:ctx.metadata.digest }
    }
    It 'blocks stale evidence, pending imports, foreign ownership and unsafe telemetry' {
        $script:ctx.observation.stateSerial=8
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $false
        $script:ctx.observation.stateSerial=7
        $script:ctx.store.events=@(@{stack='workload';state='workload/state.tfstate';status='pending'})
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $false
        $script:ctx.store.events=@();$script:record.owner='foreign'
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $false
        $script:record.owner='workload';$script:ctx.affectedTelemetry=$true
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $false
    }
    It 'blocks freshness observations that omit a changed existing resource' {
        $script:ctx.baseline.resources=@();$script:ctx.observation.resources=@()
        & $script:bindBaseline
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $false
        $script:plan.resource_changes[0].change.actions=@('no-op')
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $false
        $script:plan.resource_changes[0].change.actions=@('create');$script:plan.resource_changes[0].change.before=$null
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $true
    }
    It 'rejects a baseline altered after approval even when it still matches the observation' {
        $script:ctx.baseline.resources[0].digest=('f'*64);$script:ctx.observation.resources=@($script:ctx.baseline.resources)
        [IO.File]::WriteAllText($script:ctx.baselinePath,(ConvertTo-Json -InputObject $script:ctx.baseline -Depth 20 -Compress))
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $false
    }
    It 'rejects substituted plans and unapproved imports' {
        $script:plan.resource_changes[0].change.importing=@{id=$script:id}
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $false
        [IO.File]::WriteAllText($script:planFile,'substituted')
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $false
    }
    It 'validates the exact two-resource workload pilot and rejects shared imports in workload scope' {
        $other='/subscriptions/s/resourceGroups/rg/providers/Example/things/b'
        $script:ctx.baseline.resources+=@(@{id=$other;apiVersion='2024-01-01';digest=('e'*64)});$script:ctx.observation.resources=@($script:ctx.baseline.resources)
        & $script:bindBaseline
        $script:ctx.ownershipRecords=@($script:record,@{id=$other;owner='workload';classification='verified';protected=$false})
        $script:plan.resource_changes=@(
            @{address='azapi_resource.first';mode='managed';change=@{actions=@('no-op');importing=@{id=$script:id};after=@{id=$script:id};after_unknown=@{}}},
            @{address='azapi_resource.second';mode='managed';change=@{actions=@('no-op');importing=@{id=$other};after=@{id=$other};after_unknown=@{}}}
        )
        $script:ctx.import=$true;$script:ctx.importKind='pilot'
        $script:ctx.expectedImports=@(@{address='azapi_resource.first';id=$script:id},@{address='azapi_resource.second';id=$other})
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $true
        $script:ctx.baseline.resources=@($script:ctx.baseline.resources[0]);$script:ctx.observation.resources=@($script:ctx.baseline.resources)
        & $script:bindBaseline
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $false
        $script:ctx.baseline.resources+=@(@{id=$other;apiVersion='2024-01-01';digest=('e'*64)});$script:ctx.observation.resources=@($script:ctx.baseline.resources)
        & $script:bindBaseline
        $script:ctx.expectedImports[1].id='/subscriptions/s/resourceGroups/rg/providers/Example/things/wrong'
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $false
        $script:ctx.importKind='shared';$script:ctx.expectedImports=@($script:ctx.expectedImports[0]);$script:plan.resource_changes=@($script:plan.resource_changes[0])
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $false
    }
    It 'requires a fresh complete group and dependency observation before deletion' {
        $group='/subscriptions/s/resourceGroups/rg'
        $script:ctx.baseline.resources+=@(@{id=$group;apiVersion='2024-01-01';digest=('e'*64)});$script:ctx.observation.resources=@($script:ctx.baseline.resources)
        & $script:bindBaseline
        $script:ctx.ownershipRecords=@($script:record,@{id=$group;owner='workload';classification='verified';protected=$false})
        $script:plan.resource_changes=@(@{address='azapi_resource.group';mode='managed';change=@{actions=@('delete');before=@{id=$group};after=$null}})
        (Test-DeploymentPreflight -Context $script:ctx).allowed | Should Be $false
        $script:calls=0
        $readGroup={param($id) $script:calls++; @{groupId=$id;inventoryComplete=$true;dependenciesComplete=$true;listedResources=@($script:id);blockingDependencies=@()}}
        (Test-DeploymentPreflight -Context $script:ctx -ReadGroup $readGroup).allowed | Should Be $false
        $script:plan.resource_changes+=@(@{address='azapi_resource.example';mode='managed';change=@{actions=@('delete');before=@{id=$script:id};after=$null}})
        (Test-DeploymentPreflight -Context $script:ctx -ReadGroup $readGroup).allowed | Should Be $true
        $script:calls | Should Be 2
        $script:plan.resource_changes[1].change.actions=@('delete','create')
        (Test-DeploymentPreflight -Context $script:ctx -ReadGroup $readGroup).allowed | Should Be $false
        $script:plan.resource_changes[1].change.actions=@('delete')
        $incomplete={param($id) @{groupId=$id;inventoryComplete=$false;dependenciesComplete=$true;listedResources=@($script:id);blockingDependencies=@()}}
        (Test-DeploymentPreflight -Context $script:ctx -ReadGroup $incomplete).allowed | Should Be $false
    }
    It 'blocks a resource creation inside a group being deleted even when the group is currently empty' {
        $group='/subscriptions/s/resourceGroups/rg'
        $script:ctx.baseline.resources+=@(@{id=$group;apiVersion='2024-01-01';digest=('e'*64)});$script:ctx.observation.resources=@($script:ctx.baseline.resources)
        & $script:bindBaseline
        $script:ctx.ownershipRecords=@($script:record,@{id=$group;owner='workload';classification='verified';protected=$false})
        $script:plan.resource_changes=@(@{address='azapi_resource.group';mode='managed';change=@{actions=@('delete');before=@{id=$group};after=$null}},@{address='azapi_resource.example';mode='managed';change=@{actions=@('create');before=$null;after=@{id=$script:id}}})
        $readGroup={param($id) @{groupId=$id;inventoryComplete=$true;dependenciesComplete=$true;listedResources=@();blockingDependencies=@()}}
        (Test-DeploymentPreflight -Context $script:ctx -ReadGroup $readGroup).allowed | Should Be $false
    }
    It 'runs the composed checks while locked and applies only the bound plan' {
        $execution=@{trusted=$true;merged=$true;approved=$true;compatible=$true;state='workload/state.tfstate';artifact=$script:planFile;import=$false}
        $lockPath=Join-Path $TestDrive 'workload-lock'
        $lock={param($c) [IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}
        $script:applied=@()
        $apply={param($artifact) $script:applied+=@($artifact)}
        Invoke-WorkloadDeployment -Execution $execution -Preflight $script:ctx -AcquireLock $lock -Apply $apply
        $script:applied.Count | Should Be 1
        $script:applied[0] | Should Be $script:planFile
        $execution.state='other';$script:applied=@();$blocked=$false
        try {Invoke-WorkloadDeployment -Execution $execution -Preflight $script:ctx -AcquireLock $lock -Apply $apply} catch {$blocked=$true}
        $blocked | Should Be $true
        $script:applied.Count | Should Be 0
    }
    It 'does not apply when the composed preflight rejects the plan' {
        $execution=@{trusted=$true;merged=$true;approved=$true;compatible=$true;state='workload/state.tfstate';artifact=$script:planFile;import=$false}
        $lockPath=Join-Path $TestDrive 'failed-workload-lock'
        $lock={param($c) [IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}
        $script:applied=@();$apply={param($artifact) $script:applied+=@($artifact)}
        $script:ctx.observation.complete=$false;$blocked=$false
        try {Invoke-WorkloadDeployment -Execution $execution -Preflight $script:ctx -AcquireLock $lock -Apply $apply} catch {$blocked=$true}
        $blocked | Should Be $true
        $script:applied.Count | Should Be 0
    }
    It 'never applies for unbound approval, the wrong run, drift or substituted artifacts' {
        $execution=@{trusted=$true;merged=$true;approved=$true;compatible=$true;state='workload/state.tfstate';artifact=$script:planFile;import=$false}
        $lockPath=Join-Path $TestDrive 'mismatch-workload-lock'
        $lock={param($c) [IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}
        $script:applied=@();$apply={param($artifact) $script:applied+=@($artifact)}
        foreach($scenario in @('approval','run','state','plan','baseline')) {
            switch($scenario) {
                'approval' { $script:ctx.approval.approved=$false }
                'run' { $script:ctx.merge.runId='43' }
                'state' { $script:ctx.observation.stateSerial=8 }
                'plan' { [IO.File]::WriteAllText($script:planFile,'changed plan') }
                'baseline' { [IO.File]::AppendAllText($script:ctx.baselinePath,' ') }
            }
            $blocked=$false
            try { Invoke-WorkloadDeployment -Execution $execution -Preflight $script:ctx -AcquireLock $lock -Apply $apply } catch { $blocked=$true }
            $blocked | Should Be $true
            $script:applied.Count | Should Be 0
            switch($scenario) {
                'approval' { $script:ctx.approval.approved=$true }
                'run' { $script:ctx.merge.runId='42' }
                'state' { $script:ctx.observation.stateSerial=7 }
                'plan' { [IO.File]::WriteAllText($script:planFile,'approved plan fixture') }
                'baseline' { & $script:bindBaseline }
            }
        }
    }
    It 'checks group contents under the lock immediately before apply' {
        $group='/subscriptions/s/resourceGroups/rg'
        $script:ctx.baseline.resources+=@(@{id=$group;apiVersion='2024-01-01';digest=('e'*64)});$script:ctx.observation.resources=@($script:ctx.baseline.resources)
        & $script:bindBaseline
        $script:ctx.ownershipRecords=@($script:record,@{id=$group;owner='workload';classification='verified';protected=$false})
        $script:plan.resource_changes=@(@{address='azapi_resource.group';mode='managed';change=@{actions=@('delete');before=@{id=$group};after=$null}},@{address='azapi_resource.example';mode='managed';change=@{actions=@('delete');before=@{id=$script:id};after=$null}})
        $execution=@{trusted=$true;merged=$true;approved=$true;compatible=$true;state='workload/state.tfstate';artifact=$script:planFile;import=$false}
        $lockPath=Join-Path $TestDrive 'group-workload-lock';$script:steps=[System.Collections.Generic.List[string]]::new()
        $lock={param($c) [IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}
        $groupRead={param($id) $blocked=$false;try {$other=[IO.File]::Open($lockPath,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None);$other.Dispose()} catch {$blocked=$true};if(-not $blocked){throw 'Lock not held.'};$script:steps.Add('group');@{groupId=$id;inventoryComplete=$true;dependenciesComplete=$true;listedResources=@($script:id);blockingDependencies=@()}}
        $apply={param($artifact) $script:steps.Add('apply')}
        Invoke-WorkloadDeployment -Execution $execution -Preflight $script:ctx -AcquireLock $lock -Apply $apply -ReadGroup $groupRead
        ($script:steps -join ',') | Should Be 'group,apply'
    }
    It 'records a pending event before a verified pilot apply' {
        $other='/subscriptions/s/resourceGroups/rg/providers/Example/things/b'
        $script:ctx.baseline.resources+=@(@{id=$other;apiVersion='2024-01-01';digest=('e'*64)});$script:ctx.observation.resources=@($script:ctx.baseline.resources)
        & $script:bindBaseline
        $script:ctx.ownershipRecords=@($script:record,@{id=$other;owner='workload';classification='verified';protected=$false})
        $script:plan.resource_changes=@(@{address='azapi_resource.first';mode='managed';change=@{actions=@('no-op');importing=@{id=$script:id};after=@{id=$script:id};after_unknown=@{}}},@{address='azapi_resource.second';mode='managed';change=@{actions=@('no-op');importing=@{id=$other};after=@{id=$other};after_unknown=@{}}})
        $script:ctx.import=$true;$script:ctx.importKind='pilot';$script:ctx.expectedImports=@(@{address='azapi_resource.first';id=$script:id},@{address='azapi_resource.second';id=$other})
        $execution=@{trusted=$true;merged=$true;approved=$true;compatible=$true;state='workload/state.tfstate';artifact=$script:planFile;import=$true}
        $lockPath=Join-Path $TestDrive 'import-workload-lock';$script:steps=[System.Collections.Generic.List[string]]::new()
        $lock={param($c) [IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}
        $pending={param($c) $script:steps.Add('pending');$true};$apply={param($artifact) $script:steps.Add('apply')};$verify={param($c) $script:steps.Add('verify');$true}
        Invoke-WorkloadDeployment -Execution $execution -Preflight $script:ctx -AcquireLock $lock -Apply $apply -WritePendingImport $pending -VerifyImport $verify
        ($script:steps -join ',') | Should Be 'pending,apply,verify'
    }
    It 'does not apply if the artifact changes while import evidence is persisted' {
        $other='/subscriptions/s/resourceGroups/rg/providers/Example/things/b'
        $script:ctx.baseline.resources+=@(@{id=$other;apiVersion='2024-01-01';digest=('e'*64)});$script:ctx.observation.resources=@($script:ctx.baseline.resources)
        & $script:bindBaseline
        $script:ctx.ownershipRecords=@($script:record,@{id=$other;owner='workload';classification='verified';protected=$false})
        $script:plan.resource_changes=@(@{address='azapi_resource.first';mode='managed';change=@{actions=@('no-op');importing=@{id=$script:id};after=@{id=$script:id};after_unknown=@{}}},@{address='azapi_resource.second';mode='managed';change=@{actions=@('no-op');importing=@{id=$other};after=@{id=$other};after_unknown=@{}}})
        $script:ctx.import=$true;$script:ctx.importKind='pilot';$script:ctx.expectedImports=@(@{address='azapi_resource.first';id=$script:id},@{address='azapi_resource.second';id=$other})
        $execution=@{trusted=$true;merged=$true;approved=$true;compatible=$true;state='workload/state.tfstate';artifact=$script:planFile;import=$true}
        $lockPath=Join-Path $TestDrive 'substitution-lock';$script:applied=$false
        $lock={param($c) [IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}
        $pending={param($c) [IO.File]::WriteAllText($script:planFile,'substituted');$true}
        $apply={param($artifact) $script:applied=$true};$verify={param($c) $true};$blocked=$false
        try {Invoke-WorkloadDeployment -Execution $execution -Preflight $script:ctx -AcquireLock $lock -Apply $apply -WritePendingImport $pending -VerifyImport $verify} catch {$blocked=$true}
        $blocked | Should Be $true
        $script:applied | Should Be $false
    }
    It 'does not apply if the approved baseline changes after preflight' {
        $execution=@{trusted=$true;merged=$true;approved=$true;compatible=$true;state='workload/state.tfstate';artifact=$script:planFile;import=$false}
        $lockPath=Join-Path $TestDrive 'baseline-substitution-lock';$script:applied=$false
        $lock={param($c) [IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}
        $groupRead={param($id) [IO.File]::WriteAllText($script:ctx.baselinePath,'{}');@{groupId=$id;inventoryComplete=$true;dependenciesComplete=$true;listedResources=@();blockingDependencies=@()}}
        $group='/subscriptions/s/resourceGroups/rg'
        $script:ctx.baseline.resources+=@(@{id=$group;apiVersion='2024-01-01';digest=('e'*64)});$script:ctx.observation.resources=@($script:ctx.baseline.resources);& $script:bindBaseline
        $script:ctx.ownershipRecords=@($script:record,@{id=$group;owner='workload';classification='verified';protected=$false})
        $script:plan.resource_changes=@(@{address='azapi_resource.group';mode='managed';change=@{actions=@('delete');before=@{id=$group};after=$null}})
        $apply={param($artifact) $script:applied=$true};$blocked=$false
        try {Invoke-WorkloadDeployment -Execution $execution -Preflight $script:ctx -AcquireLock $lock -Apply $apply -ReadGroup $groupRead} catch {$blocked=$true}
        $blocked | Should Be $true
        $script:applied | Should Be $false
    }
}
