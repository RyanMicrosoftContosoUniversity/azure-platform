. (Join-Path $PSScriptRoot 'test-dashboard-scope-manifest.ps1')
. (Join-Path $PSScriptRoot 'invoke-dashboard-pilot-plan.ps1')
. (Join-Path $PSScriptRoot '..\inventory\test-state-ownership.ps1')

function Get-FoundationBackendContainers {
    [CmdletBinding()]
    param()
    try {
        $json=& az storage container list --account-name terraformsaeheus2 --auth-mode login -o json --only-show-errors
        if($LASTEXITCODE -ne 0){throw 'Container listing failed.'}
        $items=@(ConvertFrom-Json -InputObject ($json -join "`n") -ErrorAction Stop)
        $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach($item in $items){if(-not $item.name -or -not $seen.Add([string]$item.name)){throw 'Invalid container listing.'}}
        [pscustomobject]@{complete=$true;names=@($seen)}
    } catch { [pscustomobject]@{complete=$false;names=@()} }
}

function Invoke-TrustedDashboardPlan {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$ReviewedRoot, [Parameter(Mandatory)][string]$ManifestPath,
        [Parameter(Mandatory)][string]$ManifestDigest, [Parameter(Mandatory)][string]$Reviewer,
        [Parameter(Mandatory)][string]$PrivateInputPath, [Parameter(Mandatory)][string]$ScratchRoot,
        [Parameter(Mandatory)][string]$SubscriptionId, [Parameter(Mandatory)][string]$RunId,
        [Parameter(Mandatory)][string]$PrId, [Parameter(Mandatory)][string]$Commit,
        [Parameter(Mandatory)][string]$Tree, [Parameter(Mandatory)][string]$Environment,
        [Parameter(Mandatory)][int]$PipelineId
    )
    $denied=[pscustomobject]@{allowed=$false};$stage=$null;$success=$false
    try {
        if($ManifestDigest -cnotmatch '^[a-f0-9]{64}$' -or $RunId -notmatch '^[1-9][0-9]*$' -or $PrId -notmatch '^[1-9][0-9]*$' -or
            $Commit -cnotmatch '^[a-f0-9]{40}$' -or $Tree -cnotmatch '^[a-f0-9]{40}$' -or $PipelineId -lt 1){return $denied}
        $repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..')).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
        foreach($path in @($ReviewedRoot,$ManifestPath,$PrivateInputPath,$ScratchRoot)){
            $item=Get-Item -LiteralPath $path -Force -ErrorAction Stop
            if([IO.Path]::GetFullPath($item.FullName).StartsWith($repo,[StringComparison]::OrdinalIgnoreCase)){return $denied}
            if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){return $denied}
            $parent=if($item.PSIsContainer){$item}else{$item.Directory}
            for(;$parent;$parent=$parent.Parent){if($parent.Attributes -band [IO.FileAttributes]::ReparsePoint){return $denied}}
        }
        if((Get-FileHash -LiteralPath $ManifestPath -Algorithm SHA256).Hash.ToLowerInvariant() -cne $ManifestDigest){return $denied}
        $manifest=Get-Content -Raw -LiteralPath $ManifestPath | ConvertFrom-Json -ErrorAction Stop
        $scope=Test-DashboardScopeManifest -Manifest $manifest -Environment $Environment -Reviewer $Reviewer
        if(-not $scope.allowed -or $scope.subscription -ine $SubscriptionId -or
            -not (Test-ReviewedDashboardSource -Root $ReviewedRoot -ExpectedHashes $scope.sourceHashes).allowed -or
            (Get-FileHash -LiteralPath $PrivateInputPath -Algorithm SHA256).Hash.ToLowerInvariant() -cne $manifest.inputDigest){return $denied}
        $inputValues=Get-Content -Raw -LiteralPath $PrivateInputPath | ConvertFrom-Json -AsHashtable -ErrorAction Stop
        if($inputValues.Count -ne 2 -or $inputValues.subscription_id -ine $scope.subscription -or
            $inputValues.data_factory_resource_id -ine $manifest.externalDataFactoryId){return $denied}
        $containers=Get-FoundationBackendContainers
        if($containers.complete -isnot [bool] -or -not $containers.complete -or @($containers.names).Count -ne 1 -or $containers.names[0] -cne 'tf-state-container'){return [pscustomobject]@{allowed=$false;reason='backend-container-coverage-unresolved'}}
        $ownership=Test-FoundationStateOwnership -ResourceIds @($scope.group,$scope.dashboard) -Locations @(@{account='terraformsaeheus2';container='tf-state-container'}) -ProposedKey $manifest.stateKey -LocationsComplete
        if($ownership.eligible -isnot [bool] -or -not $ownership.eligible){return [pscustomobject]@{allowed=$false;reason='state-ownership-unresolved'}}
        $resources=@(@{id=$scope.group;category='dependencies';apiVersion='2021-04-01'},@{id=$scope.dashboard;category='dependencies';apiVersion='2022-12-01-preview'})
        $result=Invoke-DashboardPilotPlan -Root $ReviewedRoot -PrivateRoot $ScratchRoot -Subscription $scope.subscription -StateKey $manifest.stateKey -Assignments @() -InputPath $PrivateInputPath -InputIdentity $manifest.inputIdentity -InputDigest $manifest.inputDigest -Resources $resources -ScopeComplete $true -RunId $RunId -PrId $PrId -Commit $Commit -Tree $Tree -Environment $Environment -ArtifactLocation "azuredevops://Fabric/$PipelineId/$RunId/dashboard-plan" -PlanContext 'linux-terraform-1.13.4-azurerm-4.80.0' -ExportSourceHashes $scope.sourceHashes -ScopeDigest $ManifestDigest
        if((Get-FileHash -LiteralPath $ManifestPath -Algorithm SHA256).Hash.ToLowerInvariant() -cne $ManifestDigest -or
            (Get-FileHash -LiteralPath $PrivateInputPath -Algorithm SHA256).Hash.ToLowerInvariant() -cne $manifest.inputDigest){return $denied}
        $metadata=Get-Content -Raw -LiteralPath $result.metadataPath | ConvertFrom-Json -ErrorAction Stop
        if($metadata.scopeDigest -cne $ManifestDigest -or $metadata.inputDigest -cne $manifest.inputDigest -or
            $metadata.runId -cne $RunId -or $metadata.prId -cne $PrId -or $metadata.commit -cne $Commit -or $metadata.tree -cne $Tree -or
            $metadata.state -cne $manifest.stateKey -or $metadata.environment -cne $Environment -or
            $metadata.artifactLocation -cne "azuredevops://Fabric/$PipelineId/$RunId/dashboard-plan"){return $denied}
        $pairs=@(@($result.planPath,'plan.tfplan','digest'),@($result.renderingPath,'plan.txt','renderingDigest'),@($result.baselinePath,'baseline.json','baselineDigest'))
        foreach($pair in $pairs){
            $file=Get-Item -LiteralPath $pair[0] -Force -ErrorAction Stop
            if($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $file.Name -cne $pair[1] -or
                (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -cne $metadata.($pair[2])){return $denied}
        }
        $stage=New-Item -ItemType Directory -Path (Join-Path $ScratchRoot ('dashboard-artifact-'+[guid]::NewGuid().ToString('N'))) -ErrorAction Stop
        foreach($pair in $pairs){
            Copy-Item -LiteralPath $pair[0] -Destination (Join-Path $stage.FullName $pair[1]) -ErrorAction Stop
            if((Get-FileHash -LiteralPath (Join-Path $stage.FullName $pair[1]) -Algorithm SHA256).Hash.ToLowerInvariant() -cne $metadata.($pair[2])){return $denied}
        }
        $metaHash=(Get-FileHash -LiteralPath $result.metadataPath -Algorithm SHA256).Hash.ToLowerInvariant()
        Copy-Item -LiteralPath $result.metadataPath -Destination (Join-Path $stage.FullName 'metadata.json') -ErrorAction Stop
        if((Get-FileHash -LiteralPath (Join-Path $stage.FullName 'metadata.json') -Algorithm SHA256).Hash.ToLowerInvariant() -cne $metaHash){return $denied}
        $success=$true
        [pscustomobject]@{allowed=$true;artifactDirectory=$stage.FullName;metadataDigest=$metaHash}
    } catch { $denied }
    finally {if($stage -and -not $success){Remove-Item -LiteralPath $stage.FullName -Recurse -Force -ErrorAction Stop}}
}
