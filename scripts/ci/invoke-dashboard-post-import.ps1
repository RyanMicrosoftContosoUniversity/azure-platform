. (Join-Path $PSScriptRoot 'test-reviewed-dashboard-source.ps1')
. (Join-Path $PSScriptRoot 'get-backend-state-fingerprint.ps1')
. (Join-Path $PSScriptRoot 'get-backend-key-listing.ps1')
. (Join-Path $PSScriptRoot 'invoke-terraform-saved-plan.ps1')
. (Join-Path $PSScriptRoot 'read-terraform-plan.ps1')
. (Join-Path $PSScriptRoot 'test-post-import-plan.ps1')

function Invoke-DashboardPostImportVerification {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Root, [Parameter(Mandatory)][string]$ScratchRoot,
        [Parameter(Mandatory)][string]$InputPath, [Parameter(Mandatory)][string]$InputDigest,
        [Parameter(Mandatory)][hashtable]$SourceHashes, [Parameter(Mandatory)]$Pending
    )
    $denied=[pscustomobject]@{verified=$false};$directory=$null;$success=$false
    try {
        $event=[guid]::Empty
        if($Pending.kind -cne 'pending' -or $Pending.stack -cne 'dashboards' -or
            $Pending.state -cne 'resource-groups/dashboards.tfstate' -or $Pending.planDigest -cnotmatch '^[a-f0-9]{64}$' -or
            -not [guid]::TryParseExact([string]$Pending.eventId,'D',[ref]$event) -or $event.ToString() -cne $Pending.eventId -or
            $InputDigest -cnotmatch '^[a-f0-9]{64}$') { return $denied }
        $expectedHashes=$SourceHashes.Clone()
        $repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..')).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
        foreach($path in @($Root,$ScratchRoot,$InputPath)) {
            $item=Get-Item -LiteralPath $path -Force -ErrorAction Stop
            if([IO.Path]::GetFullPath($item.FullName).StartsWith($repo,[StringComparison]::OrdinalIgnoreCase) -or
                ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $denied }
            $parent=if($item.PSIsContainer){$item}else{$item.Directory}
            for(;$parent;$parent=$parent.Parent){if($parent.Attributes -band [IO.FileAttributes]::ReparsePoint){return $denied}}
        }
        if(-not (Test-Path -LiteralPath $Root -PathType Container) -or -not (Test-Path -LiteralPath $ScratchRoot -PathType Container) -or
            -not (Test-Path -LiteralPath $InputPath -PathType Leaf) -or
            (Get-FileHash -LiteralPath $InputPath -Algorithm SHA256).Hash.ToLowerInvariant() -cne $InputDigest -or
            -not (Test-ReviewedDashboardSource -Root $Root -ExpectedHashes $expectedHashes).allowed) { return $denied }
        $stateKey=[string]$Pending.state;$importDigest=[string]$Pending.planDigest;$eventId=[string]$Pending.eventId
        $before=Get-BackendStateFingerprint -Key $stateKey
        $lineage=[guid]::Empty
        if($before.available -isnot [bool] -or -not $before.available -or $before.exists -isnot [bool] -or -not $before.exists -or
            $before.stateKey -cne $stateKey -or -not [guid]::TryParseExact([string]$before.lineage,'D',[ref]$lineage) -or
            ($before.serial -isnot [int] -and $before.serial -isnot [long]) -or $before.serial -lt 0 -or
            $before.digest -cnotmatch '^[a-f0-9]{64}$') { return $denied }
        $expectedLineage=$lineage.ToString();$expectedSerial=[long]$before.serial;$expectedStateDigest=[string]$before.digest
        $listing=Get-BackendKeyListing
        $directory=New-Item -ItemType Directory -Path (Join-Path $ScratchRoot ('dashboard-post-import-'+[guid]::NewGuid().ToString('N'))) -ErrorAction Stop
        $planPath=Join-Path $directory.FullName 'no-change.tfplan';$renderingPath=Join-Path $directory.FullName 'no-change.txt'
        $backend=@{account='terraformsaeheus2';container='tf-state-container';key=$stateKey}
        $assignments=@(@{stack='dashboards';key=$stateKey;verified=$true})
        Invoke-TerraformSavedPlan -Root $Root -PlanPath $planPath -RenderingPath $renderingPath `
            -DataDirectory (Join-Path $directory.FullName 'terraform-data') -Backend $backend -Stack 'dashboards' `
            -Assignments $assignments -Listing $listing -Mode adopted -VariableFilePath $InputPath
        $planDigest=(Get-FileHash -LiteralPath $planPath -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
        $pattern='^(TF_CLI_ARGS(?:_|$)|TF_VAR_|TF_TOKEN_|TF_CLI_CONFIG_FILE$|TF_PLUGIN_CACHE_DIR$|TF_WORKSPACE$|TF_DATA_DIR$|TF_LOG(?:_PATH)?$|TERRAFORM_CONFIG$|TFE_TOKEN$)'
        $saved=@(Get-ChildItem Env: | Where-Object { $_.Name -match $pattern })
        try {
            foreach($entry in $saved){Remove-Item -LiteralPath "Env:$($entry.Name)"}
            $env:TF_DATA_DIR=Join-Path $directory.FullName 'terraform-data'
            $env:TF_CLI_CONFIG_FILE=Join-Path $env:TF_DATA_DIR 'terraform.rc'
            $plan=Read-TerraformPlan -Root $Root -PlanPath $planPath -ExpectedDigest $planDigest
        } finally {
            Get-ChildItem Env: | Where-Object { $_.Name -match $pattern } | ForEach-Object {Remove-Item -LiteralPath "Env:$($_.Name)"}
            foreach($entry in $saved){Set-Item -LiteralPath "Env:$($entry.Name)" -Value $entry.Value}
        }
        $addresses=@('azurerm_resource_group.resource_group','azurerm_portal_dashboard.dashboard')
        if(@($plan.resource_changes | Where-Object { $_.mode -ceq 'managed' }).Count -ne $addresses.Count -or
            -not (Test-PostImportPlan -Plan $plan -ExpectedAddresses $addresses).allowed) { return $denied }
        $after=Get-BackendStateFingerprint -Key $stateKey
        if($after.available -isnot [bool] -or -not $after.available -or $after.exists -isnot [bool] -or -not $after.exists -or
            $after.stateKey -cne $stateKey -or $after.lineage -cne $expectedLineage -or
            ($after.serial -isnot [int] -and $after.serial -isnot [long]) -or [long]$after.serial -ne $expectedSerial -or
            $after.digest -cne $expectedStateDigest -or
            $Pending.kind -cne 'pending' -or $Pending.stack -cne 'dashboards' -or $Pending.state -cne $stateKey -or
            $Pending.eventId -cne $eventId -or $Pending.planDigest -cne $importDigest -or
            (Get-FileHash -LiteralPath $planPath -Algorithm SHA256).Hash.ToLowerInvariant() -cne $planDigest -or
            (Get-FileHash -LiteralPath $InputPath -Algorithm SHA256).Hash.ToLowerInvariant() -cne $InputDigest -or
            -not (Test-ReviewedDashboardSource -Root $Root -ExpectedHashes $expectedHashes).allowed) { return $denied }
        $evidence=[ordered]@{formatVersion=1;kind='dashboard-post-import-verification';eventId=$eventId;stack='dashboards';state=$stateKey;importPlanDigest=$importDigest;stateLineage=$expectedLineage;importSerial=$expectedSerial;stateDigest=$expectedStateDigest;noChangePlanDigest=$planDigest;noChanges=$true}
        $evidencePath=Join-Path $directory.FullName 'verification.json'
        $bytes=[Text.UTF8Encoding]::new($false).GetBytes(($evidence | ConvertTo-Json -Compress))
        $stream=[IO.File]::Open($evidencePath,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try {$stream.Write($bytes,0,$bytes.Length)} finally {$stream.Dispose()}
        $evidenceDigest=(Get-FileHash -LiteralPath $evidencePath -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
        $success=$true
        [pscustomobject]@{verified=$true;eventId=$event.ToString();stack='dashboards';state=$stateKey;importPlanDigest=$importDigest;stateLineage=$expectedLineage;importSerial=$expectedSerial;stateDigest=$expectedStateDigest;noChangePlanDigest=$planDigest;verificationDigest=$evidenceDigest;verificationPath=$evidencePath;planPath=$planPath;renderingPath=$renderingPath}
    } catch { $denied }
    finally {if($directory -and -not $success){Remove-Item -LiteralPath $directory.FullName -Recurse -Force -ErrorAction Stop}}
}
