. (Join-Path $PSScriptRoot 'test-approved-plan.ps1')
. (Join-Path $PSScriptRoot 'test-plan-freshness.ps1')
. (Join-Path $PSScriptRoot 'test-post-import-verification.ps1')
. (Join-Path $PSScriptRoot 'test-plan-ownership.ps1')
. (Join-Path $PSScriptRoot 'test-fabric-telemetry-baseline.ps1')
. (Join-Path $PSScriptRoot 'test-group-deletion.ps1')
. (Join-Path $PSScriptRoot 'test-pilot-import-plan.ps1')
. (Join-Path $PSScriptRoot 'read-terraform-plan.ps1')
. (Join-Path $PSScriptRoot 'read-approved-baseline.ps1')

function Test-DeploymentPreflight {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Context, [scriptblock]$ReadGroup)
    $denied=[pscustomobject]@{allowed=$false}
    try {
        if ($Context.scopeKind -cne 'workload' -or $Context.import -isnot [bool] -or
            $Context.ownershipComplete -isnot [bool] -or -not $Context.ownershipComplete -or
            $null -eq $Context.ownershipRecords -or $Context.affectedTelemetry -isnot [bool]) { return $denied }
        $approved=@{PlanPath=$Context.planPath;RenderingPath=$Context.renderingPath;PlanMetadata=$Context.metadata;Approval=$Context.approval;Evidence=$Context.merge;RequiredBranch=$Context.requiredBranch}
        if (-not (Test-ApprovedPlan @approved).allowed) { return $denied }
        $baseline=Read-ApprovedBaseline -Path $Context.baselinePath -Digest $Context.metadata.baselineDigest
        $plan=Read-TerraformPlan -Root $Context.terraformRoot -PlanPath $Context.planPath -ExpectedDigest $Context.metadata.digest
        if ($null -eq $plan -or $plan.resource_changes -isnot [array] -or -not (Test-ApprovedPlan @approved).allowed) { return $denied }
        $state=$Context.state; $observation=$Context.observation; $metadata=$Context.metadata
        if ($state.available -isnot [bool] -or -not $state.available -or $state.exists -isnot [bool] -or
            $state.stateKey -cne $metadata.state -or $observation.stateKey -cne $state.stateKey -or
            $observation.stateExists -isnot [bool] -or $observation.stateExists -ne $state.exists -or
            [string]$observation.stateLineage -cne [string]$state.lineage -or
            [string]$observation.stateSerial -cne [string]$state.serial -or
            [string]$observation.stateDigest -cne [string]$state.digest) { return $denied }
        if (-not (Test-PlanFreshness -ApprovedBaseline $baseline -CurrentObservation $observation -PlanDigest $metadata.digest -StateKey $metadata.state).allowed -or
            -not (Test-PostImportVerification -Store $Context.store -Stack $metadata.stack -State $metadata.state -CurrentState $state).allowed -or
            -not (Test-PlanOwnership -Plan $plan -StackName $metadata.stack -OwnershipRecords $Context.ownershipRecords -OwnershipComplete).allowed -or
            -not (Test-FabricTelemetryBaseline -AffectedStack $Context.affectedTelemetry -Evidence $Context.telemetryEvidence -CurrentSourceDigest $Context.currentSourceDigest -ExpectedWorkspaceId $Context.expectedWorkspaceId).allowed) { return $denied }
        if (-not (Test-PlanFreshnessCoverage -Plan $plan -Baseline $baseline).allowed) { return $denied }
        $imports=@($plan.resource_changes | Where-Object { $null -ne $_.change.importing })
        if ($Context.import -ne ($imports.Count -gt 0)) { return $denied }
        if ($Context.import) {
            if ($Context.expectedImports -isnot [array]) { return $denied }
            if ($Context.importKind -ceq 'pilot') {
                if (-not (Test-PilotImportPlan -Plan $plan -ExpectedImports $Context.expectedImports).allowed) { return $denied }
            } else { return $denied }
        }
        $groups=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        $explicitDeletes=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach($change in $plan.resource_changes) {
            if ($change.mode -ne 'managed' -or 'delete' -notin @($change.change.actions)) { continue }
            $id=[string]$change.change.before.id
            if (-not $id) { return $denied }
            if (($change.change.actions -join ',') -ceq 'delete') { [void]$explicitDeletes.Add($id.TrimEnd('/')) }
            if ($id -match '(?i)^/subscriptions/[^/]+/resourcegroups/[^/]+/?$') {
                if (($change.change.actions -join ',') -cne 'delete') { return $denied }
                [void]$groups.Add($id.TrimEnd('/'))
            }
        }
        if ($groups.Count -and @($plan.resource_changes | Where-Object { $_.mode -eq 'managed' -and 'create' -in @($_.change.actions) }).Count) { return $denied }
        foreach($group in $groups) {
            if (-not $ReadGroup) { return $denied }
            $contents=& $ReadGroup $group
            if ($contents.groupId -ine $group -or $contents.inventoryComplete -isnot [bool] -or -not $contents.inventoryComplete -or
                $contents.dependenciesComplete -isnot [bool] -or -not $contents.dependenciesComplete -or
                $contents.listedResources -isnot [array] -or $contents.blockingDependencies -isnot [array]) { return $denied }
            $owned=@($Context.ownershipRecords | Where-Object { $_.owner -ieq $metadata.stack -and $_.classification -ceq 'verified' -and $_.protected -is [bool] -and -not $_.protected -and $_.id -and ([string]$_.id).StartsWith($group+'/',[StringComparison]::OrdinalIgnoreCase) -and $explicitDeletes.Contains(([string]$_.id).TrimEnd('/')) } | ForEach-Object { [string]$_.id })
            if (-not (Test-GroupDeletion -GroupId $group -ListedResources $contents.listedResources -ApprovedResourceIds $owned -BlockingDependencies $contents.blockingDependencies -DependenciesComplete -InventoryComplete).allowed) { return $denied }
        }
        if (-not (Test-ApprovedPlan @approved).allowed) { return $denied }
        $null=Read-ApprovedBaseline -Path $Context.baselinePath -Digest $Context.metadata.baselineDigest
        [pscustomobject]@{allowed=$true}
    } catch { $denied }
}
