param(
    [Parameter(Mandatory)][ValidateSet('plan', 'apply')][string]$Phase,
    [Parameter(Mandatory)][ValidateSet('import', 'destroy', 'create')][string]$Action,
    [Parameter(Mandatory)][string]$Workload,
    [Parameter(Mandatory)][string]$PlanDirectory,
    [string]$ExpectedDigest
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'test-workload-plan.ps1')
. (Join-Path $PSScriptRoot 'get-resource-group-contents.ps1')
. (Join-Path $PSScriptRoot 'assert-workload-initialization.ps1')

# The workload name is the folder name, the resource group name and the state key.
if ($Workload -notmatch '^[A-Za-z0-9_-]+$') { throw 'Invalid workload name.' }
$stack = Join-Path $PSScriptRoot "../../stacks/resource-groups/$Workload"
$marker = Join-Path $stack 'disposable.json'
if (-not (Test-Path -LiteralPath $marker) -or (Get-Content -Raw -LiteralPath $marker | ConvertFrom-Json).disposable -isnot [bool] -or
    -not (Get-Content -Raw -LiteralPath $marker | ConvertFrom-Json).disposable) {
    throw "'$Workload' is not marked as a disposable workload."
}
Assert-WorkloadInitialization
$planFile = Join-Path $PlanDirectory 'approved.tfplan'

function Invoke-Terraform {
    & terraform "-chdir=$stack" @args
    if ($LASTEXITCODE -ne 0) { throw "terraform $($args[0]) failed." }
}

function Read-Plan { Invoke-Terraform show -json $planFile | ConvertFrom-Json }

function Assert-GroupContents($Plan) {
    if ($Action -ne 'destroy') { return }
    $groupId = "/subscriptions/$subscription/resourceGroups/$Workload"
    $contents = Get-ResourceGroupContents -GroupId $groupId
    if ($contents.listingComplete -isnot [bool] -or -not $contents.listingComplete) {
        throw 'Unable to obtain a complete resource group listing.'
    }
    $planned = @($Plan.resource_changes | ForEach-Object { $_.change.before.id })
    $untracked = @($contents.resourceIds | Where-Object { $_ -and $_ -notin $planned })
    if ($untracked.Count) { throw "The resource group contains resources Terraform does not track: $($untracked -join ', ')" }
    if ($contents.coverageComplete -isnot [bool] -or -not $contents.coverageComplete) {
        throw 'Resource group child and extension resource coverage is incomplete.'
    }
    throw 'Destroy is disabled: complete dependency evidence and a lock held across the final check and apply are unavailable.'
}

$subscription = az account show --query id -o tsv
if ($LASTEXITCODE -ne 0) { throw 'Azure sign-in is unavailable.' }
$env:TF_VAR_subscription_id = $subscription
$env:ARM_SUBSCRIPTION_ID = $subscription
if ($env:idToken) {
    $env:ARM_CLIENT_ID = $env:servicePrincipalId
    $env:ARM_TENANT_ID = $env:tenantId
    $env:ARM_OIDC_TOKEN = $env:idToken
    $env:ARM_USE_OIDC = 'true'
}

Invoke-Terraform init -input=false -no-color -lockfile=readonly "-backend-config=key=resource-groups/$Workload.tfstate"

if ($Phase -eq 'plan') {
    New-Item -ItemType Directory -Force -Path $PlanDirectory | Out-Null
    $options = @('-input=false', '-no-color', "-out=$planFile", "-var=import_existing=$(($Action -eq 'import').ToString().ToLower())")
    if ($Action -eq 'destroy') { $options += '-destroy' }
    Invoke-Terraform plan @options
    $plan = Read-Plan
    $problems = @(Test-WorkloadPlan -Plan $plan -Action $Action -SubscriptionId $subscription -ResourceGroup $Workload)
    if ($problems.Count) { throw "Unsafe plan:`n$($problems -join "`n")" }
    Assert-GroupContents $plan
    $digest = (Get-FileHash -LiteralPath $planFile -Algorithm SHA256).Hash
    Write-Host "Plan SHA256: $digest"
    Write-Host "##vso[task.setvariable variable=digest;isOutput=true]$digest"
    return
}

if (-not $ExpectedDigest -or (Get-FileHash -LiteralPath $planFile -Algorithm SHA256).Hash -cne $ExpectedDigest) {
    throw 'The downloaded plan does not match the approved plan.'
}
$plan = Read-Plan
$problems = @(Test-WorkloadPlan -Plan $plan -Action $Action -SubscriptionId $subscription -ResourceGroup $Workload)
if ($problems.Count) { throw "Unsafe plan:`n$($problems -join "`n")" }
Assert-GroupContents $plan
throw 'Apply is disabled: a trusted approved baseline and protected lock for a fresh comparison are unavailable. A new plan is required once they are configured.'
Invoke-Terraform apply -input=false -no-color $planFile

if ($Action -eq 'destroy') {
    $exists = az group exists --name $Workload
    if ($LASTEXITCODE -ne 0 -or $exists -ne 'false') { throw 'The resource group still exists.' }
    Write-Host "Resource group '$Workload' was deleted."
} else {
    Invoke-Terraform plan -input=false -no-color -detailed-exitcode -var=import_existing=false
    Write-Host 'Follow-up plan reports no changes.'
}
