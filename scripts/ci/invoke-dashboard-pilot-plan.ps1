. (Join-Path $PSScriptRoot 'inspect-dashboard-providers.ps1')
. (Join-Path $PSScriptRoot 'get-backend-key-listing.ps1')
. (Join-Path $PSScriptRoot 'get-plan-freshness-observation.ps1')
. (Join-Path $PSScriptRoot 'invoke-terraform-saved-plan.ps1')
. (Join-Path $PSScriptRoot 'invoke-observed-plan.ps1')
. (Join-Path $PSScriptRoot 'test-pilot-import-plan.ps1')
. (Join-Path $PSScriptRoot 'write-plan-metadata.ps1')

function Invoke-DashboardPilotPlan {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Root, [Parameter(Mandatory)][string]$PrivateRoot,
        [Parameter(Mandatory)][string]$Subscription, [Parameter(Mandatory)][string]$StateKey,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Assignments,
        [Parameter(Mandatory)][string]$InputPath, [Parameter(Mandatory)][string]$InputIdentity,
        [Parameter(Mandatory)][string]$InputDigest, [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Resources,
        [Parameter(Mandatory)]$ScopeComplete, [Parameter(Mandatory)][string]$RunId,
        [Parameter(Mandatory)][string]$PrId, [Parameter(Mandatory)][string]$Commit,
        [Parameter(Mandatory)][string]$Tree, [Parameter(Mandatory)][string]$Environment,
        [Parameter(Mandatory)][string]$ArtifactLocation, [Parameter(Mandatory)][string]$PlanContext,
        [hashtable]$ExportSourceHashes, [string]$ScopeDigest
    )
    $subscriptionId=[guid]::Empty
    if(-not [guid]::TryParse($Subscription,[ref]$subscriptionId) -or $ScopeComplete -isnot [bool] -or -not $ScopeComplete -or
        $InputDigest -cnotmatch '^[a-f0-9]{64}$' -or $Commit -cnotmatch '^[a-f0-9]{40}$' -or $Tree -cnotmatch '^[a-f0-9]{40}$' -or
        $RunId -notmatch '^[1-9][0-9]*$' -or $PrId -notmatch '^[1-9][0-9]*$' -or
        [string]::IsNullOrWhiteSpace($InputIdentity) -or [string]::IsNullOrWhiteSpace($Environment) -or
        [string]::IsNullOrWhiteSpace($ArtifactLocation) -or [string]::IsNullOrWhiteSpace($PlanContext)){throw 'Incomplete pilot planning evidence.'}
    $sub=$subscriptionId.ToString();$group="/subscriptions/$sub/resourceGroups/dashboards"
    $dashboard="$group/providers/Microsoft.Portal/dashboards/7618d74a-144e-4c58-a008-468223e78176"
    foreach($required in @($group,$dashboard)) {
        if(@($Resources | Where-Object {([string]$_.id).TrimEnd('/') -ieq $required}).Count -ne 1){throw 'Pilot observation scope is incomplete.'}
    }
    $private=Get-Item -LiteralPath $PrivateRoot -ErrorAction Stop
    $inputFile=Get-Item -LiteralPath $InputPath -ErrorAction Stop
    $repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..')).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
    if(-not $private.PSIsContainer -or $inputFile.PSIsContainer -or
        ([IO.Path]::GetFullPath($private.FullName).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar).StartsWith($repo,[StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetFullPath($inputFile.FullName).StartsWith($repo,[StringComparison]::OrdinalIgnoreCase)){throw 'Protected planning paths are required.'}
    foreach($path in @($private,$inputFile)) {for($item=$path;$item;$item=$item.Parent){if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Protected planning paths must not use symbolic links.'}}}
    $export=$PSBoundParameters.ContainsKey('ExportSourceHashes')
    if($export -and $ScopeDigest -cnotmatch '^[a-f0-9]{64}$'){throw 'Reviewed scope digest is required.'}
    $sourceArgs=@{Root=$Root};if($export){$sourceArgs.ExpectedHashes=$ExportSourceHashes}
    if((Get-FileHash -LiteralPath $inputFile.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -cne $InputDigest -or
        -not (Test-ReviewedDashboardSource @sourceArgs).allowed){throw 'Reviewed pilot input or source changed.'}
    $active=& az account show --query id -o tsv --only-show-errors
    if($LASTEXITCODE -ne 0 -or ([string]$active).Trim() -ine $sub){throw 'Pilot subscription is not available.'}
    $inspection=@{Root=$Root;ScratchRoot=$private.FullName};if($export){$inspection.ExportSourceHashes=$ExportSourceHashes}
    if(-not (Invoke-DashboardProviderInspection @inspection).allowed){throw 'Provider inspection failed.'}
    $listing=Get-BackendKeyListing
    $backend=@{account='terraformsaeheus2';container='tf-state-container';key=$StateKey}
    if(-not (Test-BackendKey -Backend $backend -Stack 'dashboards' -Assignments $Assignments -Listing $listing -Mode new).allowed){throw 'Pilot state key is not available.'}
    $directory=$null;$success=$false;$oldData=$env:TF_DATA_DIR
    try {
        $directory=New-Item -ItemType Directory -Path (Join-Path $private.FullName ('pilot-plan-'+[guid]::NewGuid().ToString('N'))) -ErrorAction Stop
        $plan=Join-Path $directory.FullName 'plan.tfplan';$rendering=Join-Path $directory.FullName 'plan.txt'
        $baseline=Join-Path $directory.FullName 'baseline.json';$data=Join-Path $directory.FullName 'terraform-data'
        $vars=Join-Path $directory.FullName 'inputs.tfvars.json';$metadata=Join-Path $directory.FullName 'metadata.json'
        if($export){
            $inputJson=[IO.File]::ReadAllText($inputFile.FullName)
            $inputValues=ConvertFrom-Json -InputObject $inputJson -AsHashtable -ErrorAction Stop
            if($inputValues.Count -ne 2 -or -not $inputValues.ContainsKey('subscription_id') -or -not $inputValues.ContainsKey('data_factory_resource_id') -or
                $inputValues.subscription_id -ine $sub -or $inputValues.data_factory_resource_id -notmatch '(?i)^/subscriptions/[0-9a-f-]{36}/resourcegroups/[^/]+/providers/microsoft[.]datafactory/factories/[^/]+$') {throw 'Invalid protected dashboard inputs.'}
            [IO.File]::WriteAllText($vars,$inputJson,[Text.UTF8Encoding]::new($false))
            if((Get-FileHash -LiteralPath $vars -Algorithm SHA256).Hash.ToLowerInvariant() -cne $InputDigest){throw 'Protected dashboard inputs changed.'}
        } else {
            $inputJson=ConvertTo-Json -InputObject @{subscription_id=$sub;dashboard_template_path=$inputFile.FullName} -Compress
            [IO.File]::WriteAllText($vars,$inputJson,[Text.UTF8Encoding]::new($false))
        }
        $env:TF_DATA_DIR=$data
        $observe={
            $observation=Get-PlanFreshnessObservation -Key $StateKey -Resources $Resources -ScopeComplete
            if($observation.complete -isnot [bool] -or -not $observation.complete -or
                $observation.stateExists -isnot [bool] -or $observation.stateExists){throw 'New pilot state key is not empty.'}
            $observation
        }
        $generate={param($path) Invoke-TerraformSavedPlan -Root $Root -PlanPath $path -RenderingPath $rendering -DataDirectory $data -Backend $backend -Stack 'dashboards' -Assignments $Assignments -Listing $listing -Mode new -VariableFilePath $vars;$true}
        Invoke-ObservedPlan -Root $Root -PlanPath $plan -BaselinePath $baseline -StateKey $StateKey -Observe $observe -Generate $generate
        $digest=(Get-FileHash -LiteralPath $plan -Algorithm SHA256).Hash.ToLowerInvariant()
        $parsed=Read-TerraformPlan -Root $Root -PlanPath $plan -ExpectedDigest $digest
        $expected=if($export){@(@{address='azurerm_resource_group.resource_group';id=$group},@{address='azurerm_portal_dashboard.dashboard';id=$dashboard})}else{@(@{address='azapi_resource.resource_group';id=$group},@{address='azapi_resource.dashboard';id=$dashboard})}
        if(-not (Test-PilotImportPlan -Plan $parsed -ExpectedImports $expected).allowed -or
            -not (Test-ReviewedDashboardSource @sourceArgs).allowed -or
            (Get-FileHash -LiteralPath $inputFile.FullName -Algorithm SHA256).Hash.ToLowerInvariant() -cne $InputDigest){throw 'Pilot import-only plan is not safe.'}
        $metadataArgs=@{PlanPath=$plan;RenderingPath=$rendering;BaselinePath=$baseline;OutputPath=$metadata;RunId=$RunId;PrId=$PrId;Commit=$Commit;Tree=$Tree;Stack='dashboards';Environment=$Environment;State=$StateKey;InputIdentity=$InputIdentity;InputDigest=$InputDigest;Context=$PlanContext;ArtifactLocation=$ArtifactLocation}
        if($export){$metadataArgs.ScopeDigest=$ScopeDigest}
        Write-PlanMetadata @metadataArgs
        $success=$true
        [pscustomobject]@{planPath=$plan;renderingPath=$rendering;baselinePath=$baseline;metadataPath=$metadata;dataDirectory=$data}
    } finally {
        if($null -eq $oldData){Remove-Item Env:TF_DATA_DIR -ErrorAction SilentlyContinue}else{$env:TF_DATA_DIR=$oldData}
        if($directory -and -not $success){Remove-Item -LiteralPath $directory.FullName -Recurse -Force -ErrorAction Stop}
    }
}
