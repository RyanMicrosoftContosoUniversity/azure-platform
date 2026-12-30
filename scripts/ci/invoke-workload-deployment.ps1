. (Join-Path $PSScriptRoot 'invoke-approved-deployment.ps1')
. (Join-Path $PSScriptRoot 'test-deployment-preflight.ps1')

function Invoke-WorkloadDeployment {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Execution,
        [Parameter(Mandatory)]$Preflight,
        [Parameter(Mandatory)][scriptblock]$AcquireLock,
        [Parameter(Mandatory)][scriptblock]$Apply,
        [scriptblock]$ReadGroup,
        [scriptblock]$WritePendingImport,
        [scriptblock]$VerifyImport
    )
    $check={
        param($locked)
        if ($locked.state -cne $Preflight.metadata.state -or $locked.artifact -cne $Preflight.planPath -or
            $locked.import -isnot [bool] -or $Preflight.import -isnot [bool] -or $locked.import -ne $Preflight.import) { return $false }
        $result=Test-DeploymentPreflight -Context $Preflight -ReadGroup $ReadGroup
        return ($result.allowed -is [bool] -and $result.allowed)
    }
    $verifyArtifact={
        param($locked)
        if ($locked.state -cne $Preflight.metadata.state -or $locked.artifact -cne $Preflight.planPath -or
            $locked.import -isnot [bool] -or $Preflight.import -isnot [bool] -or $locked.import -ne $Preflight.import) { return $false }
        $result=Test-ApprovedPlan -PlanPath $Preflight.planPath -RenderingPath $Preflight.renderingPath -PlanMetadata $Preflight.metadata -Approval $Preflight.approval -Evidence $Preflight.merge -RequiredBranch $Preflight.requiredBranch
        try { $null=Read-ApprovedBaseline -Path $Preflight.baselinePath -Digest $Preflight.metadata.baselineDigest } catch { return $false }
        return ($result.allowed -is [bool] -and $result.allowed)
    }
    Invoke-ApprovedDeployment -Context $Execution -AcquireLock $AcquireLock -Check $check -Apply $Apply -WritePendingImport $WritePendingImport -VerifyImport $VerifyImport -VerifyArtifact $verifyArtifact
}
