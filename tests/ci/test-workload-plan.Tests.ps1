. (Join-Path $PSScriptRoot '..\..\scripts\ci\test-workload-plan.ps1')

$group = '/subscriptions/sub/resourceGroups/app-rg'

function New-Change($Type, $Action, $Id, $Name = 'app-rg') {
    $resource = [pscustomobject]@{ id = $Id; name = $Name; resource_group_name = $Name }
    [pscustomobject]@{ address = "$Type.x"; mode = 'managed'; type = $Type
        change = [pscustomobject]@{ actions = @($Action); before = $resource; after = $resource } }
}
function Get-Problem($Action, $Changes) {
    $plan = [pscustomobject]@{ errored = $false; resource_changes = @($Changes) }
    @(Test-WorkloadPlan -Plan $plan -Action $Action -SubscriptionId sub -ResourceGroup app-rg)
}

Describe 'Test-WorkloadPlan' {
    It 'accepts clean import, destroy and create plans, including a resumed create' {
        foreach ($case in @(@('import', 'no-op'), @('destroy', 'delete'), @('create', 'create'))) {
            (Get-Problem $case[0] @((New-Change azurerm_resource_group $case[1] $group),
                    (New-Change azurerm_static_web_app $case[1] "$group/providers/a/b/c"))).Count | Should Be 0
        }
        (Get-Problem create @((New-Change azurerm_resource_group no-op $group),
                (New-Change azurerm_static_web_app create $null))).Count | Should Be 0
    }
    It 'rejects wrong actions, empty plans and resources outside the group' {
        $rg = New-Change azurerm_resource_group delete $group
        (Get-Problem import @($rg)).Count | Should Not Be 0
        (Get-Problem destroy @()).Count | Should Not Be 0
        (Get-Problem destroy @($rg, (New-Change azurerm_static_web_app delete "$group-other/providers/a/b/c"))).Count | Should Not Be 0
        $foreign = New-Change azurerm_static_web_app create $null
        $foreign.change.after.resource_group_name = 'fabric-rg'
        (Get-Problem create @((New-Change azurerm_resource_group create $null), $foreign)).Count | Should Not Be 0
    }
    It 'rejects shared infrastructure and unsupported resource types' {
        $rg = New-Change azurerm_resource_group delete $group
        foreach ($type in 'azurerm_virtual_network', 'azurerm_private_dns_zone', 'azurerm_bastion_host',
            'azurerm_resource_group_policy_assignment', 'azapi_resource') {
            (Get-Problem destroy @($rg, (New-Change $type delete "$group/providers/a/b/c"))).Count | Should Not Be 0
        }
        (Get-Problem destroy @($rg, (New-Change azurerm_log_analytics_workspace delete "$group/providers/x/workspaces/Fabric-LAW"))).Count | Should Not Be 0
    }
    It 'rejects role assignments without an exact verified resource-group target' {
        $rg = New-Change azurerm_resource_group create $group
        $subscriptionRole = New-Change azurerm_role_assignment create $null 'subscription'
        $subscriptionRole.change.after.resource_group_name = $null
        (Get-Problem create @($rg, $subscriptionRole)).Count | Should Not Be 0
        $foreignRole = New-Change azurerm_role_assignment create $null 'foreign'
        $foreignRole.change.after.resource_group_name = 'other-rg'
        (Get-Problem create @($rg, $foreignRole)).Count | Should Not Be 0
    }
}

Describe 'Create plan resource group scope' {
    BeforeAll {
        . (Join-Path $PSScriptRoot '..\..\scripts\ci\test-workload-plan.ps1')
        function New-ScopeChange($Type, $After, $Unknown = @{}, $Action = 'create') {
            [pscustomobject]@{
                address = "$Type.example"; mode = 'managed'; type = $Type
                change = [pscustomobject]@{ actions = @($Action); after = $After; after_unknown = $Unknown }
            }
        }
        function Get-ScopeProblems($Change) {
            $group = New-ScopeChange 'azurerm_resource_group' @{ name = 'app-rg' }
            $plan = [pscustomobject]@{ errored = $false; resource_changes = @($group, $Change) }
            @(Test-WorkloadPlan -Plan $plan -Action create -SubscriptionId sub -ResourceGroup app-rg)
        }
    }
    It 'rejects subscription-scoped role assignments and missing or unknown group targets' {
        $role = New-ScopeChange 'azurerm_role_assignment' @{ scope = '/subscriptions/sub' }
        @(Get-ScopeProblems $role).Count | Should -BeGreaterThan 0
        foreach ($target in @($null, '', '  ', 'other-rg')) {
            $change = New-ScopeChange 'azurerm_static_web_app' @{ resource_group_name = $target }
            @(Get-ScopeProblems $change).Count | Should -BeGreaterThan 0
        }
        foreach ($unknown in @(@{ resource_group_name = $true }, @{ resource_group_name = 'false' }, $true)) {
            $change = New-ScopeChange 'azurerm_static_web_app' @{ resource_group_name = 'app-rg' } $unknown
            @(Get-ScopeProblems $change).Count | Should -BeGreaterThan 0
        }
    }
    It 'requires a known matching name for resource groups and no-op resources too' {
        foreach ($unknown in @(@{ name = $true }, $true)) {
            $change = New-ScopeChange 'azurerm_resource_group' @{ name = 'app-rg' } $unknown
            @(Get-ScopeProblems $change).Count | Should -BeGreaterThan 0
        }
        $change = New-ScopeChange 'azurerm_resource_group' @{}
        @(Get-ScopeProblems $change).Count | Should -BeGreaterThan 0
        $change = New-ScopeChange 'azurerm_static_web_app' @{} @{} 'no-op'
        @(Get-ScopeProblems $change).Count | Should -BeGreaterThan 0
    }
    It 'accepts known matching resource groups for creates and resumed creates' {
        foreach ($action in @('create', 'no-op')) {
            $change = New-ScopeChange 'azurerm_static_web_app' @{ resource_group_name = 'APP-RG' } @{ resource_group_name = $false } $action
            @(Get-ScopeProblems $change).Count | Should -Be 0
        }
    }
    It 'preserves existing import and destroy scope checks' {
        $group = '/subscriptions/sub/resourceGroups/app-rg'
        foreach ($case in @(@('import', 'no-op'), @('destroy', 'delete'))) {
            $changes = @(
                @{ address = 'azurerm_resource_group.x'; type = 'azurerm_resource_group'; mode = 'managed'; change = @{ actions = @($case[1]); before = @{ id = $group } } }
                @{ address = 'azurerm_static_web_app.x'; type = 'azurerm_static_web_app'; mode = 'managed'; change = @{ actions = @($case[1]); before = @{ id = "$group/providers/Microsoft.Web/staticSites/site" } } }
            )
            $plan = @{ errored = $false; resource_changes = $changes }
            @(Test-WorkloadPlan -Plan $plan -Action $case[0] -SubscriptionId sub -ResourceGroup app-rg).Count | Should -Be 0
            $changes[1].change.before.id = '/subscriptions/sub/resourceGroups/other/providers/Microsoft.Web/staticSites/site'
            @(Test-WorkloadPlan -Plan $plan -Action $case[0] -SubscriptionId sub -ResourceGroup app-rg).Count | Should -BeGreaterThan 0
        }
    }
}

Describe 'Workload lifecycle pipeline pick list' {
    It 'offers exactly the folders marked as disposable' {
        $root = Join-Path $PSScriptRoot '..\..'
        $yaml = Get-Content -Raw (Join-Path $root 'pipelines\workload-lifecycle.yml')
        $block = [regex]::Match($yaml, '(?s)- name: workload\b.*?values:(.*?)- name: action').Groups[1].Value
        $listed = @([regex]::Matches($block, '(?m)^\s*- (\S+)') | ForEach-Object { $_.Groups[1].Value })
        $marked = @(Get-ChildItem (Join-Path $root 'stacks\resource-groups\*\disposable.json') |
            ForEach-Object { $_.Directory.Name })
        if (-not $marked.Count) { $listed | Should Be 'no-approved-workload'; return }
        ($listed | Sort-Object) -join ',' | Should Be (($marked | Sort-Object) -join ',')
    }
}

Describe 'Workload lifecycle marker gating' {
    BeforeAll {
        $script:root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
        $script:lifecycle = Join-Path $script:root 'scripts/ci/invoke-workload-lifecycle.ps1'
    }
    It 'keeps unverified stacks and the pipeline sentinel unmarked and refuses them before Azure' {
        $names = @('dashboards', 'defaultresourcegroup-ccan', 'defaultresourcegroup-eus', 'no-approved-workload')
        foreach ($name in $names) {
            Test-Path (Join-Path $script:root "stacks/resource-groups/$name/disposable.json") | Should -BeFalse
            $message = ''
            try { & $script:lifecycle -Phase plan -Action import -Workload $name -PlanDirectory $TestDrive } catch { $message = "$_" }
            $message | Should Match 'not marked as a disposable workload'
        }
    }
    It 'offers only the sentinel when no markers have been approved' {
        $yaml = Get-Content -Raw (Join-Path $script:root 'pipelines/workload-lifecycle.yml')
        $block = [regex]::Match($yaml, '(?s)- name: workload\b.*?values:(.*?)- name: action').Groups[1].Value
        $listed = @([regex]::Matches($block, '(?m)^\s*- (\S+)') | ForEach-Object { $_.Groups[1].Value })
        $marked = @(Get-ChildItem (Join-Path $script:root 'stacks/resource-groups/*/disposable.json'))
        $marked.Count | Should -Be 0
        $listed.Count | Should -Be 1
        $listed[0] | Should -BeExactly 'no-approved-workload'
    }
    It 'generates a candidate stack without authorizing it' {
        $scratch = Join-Path $TestDrive 'generator'
        New-Item -ItemType Directory -Force -Path (Join-Path $scratch 'scripts'), (Join-Path $scratch 'stacks/resource-groups/my-first-static-web-app') | Out-Null
        Copy-Item (Join-Path $script:root 'scripts/new-workload-stack.ps1') (Join-Path $scratch 'scripts')
        foreach ($file in @('versions.tf', 'variables.tf', '.terraform.lock.hcl')) {
            Copy-Item -LiteralPath (Join-Path $script:root "stacks/resource-groups/my-first-static-web-app/$file") -Destination (Join-Path $scratch 'stacks/resource-groups/my-first-static-web-app')
        }
        & (Join-Path $scratch 'scripts/new-workload-stack.ps1') -Name 'candidate' -Location 'eastus2'
        Test-Path (Join-Path $scratch 'stacks/resource-groups/candidate/main.tf') | Should -BeTrue
        Test-Path (Join-Path $scratch 'stacks/resource-groups/candidate/disposable.json') | Should -BeFalse
    }
}

Describe 'Workload lifecycle script refusals' {
    $lifecycle = Join-Path $PSScriptRoot '..\..\scripts\ci\invoke-workload-lifecycle.ps1'

    It 'refuses unmarked workloads and path tricks before calling Azure or Terraform' {
        foreach ($workload in 'fabric-rg', '..', 'terraform-foundation-rg') {
            $message = ''
            try { & $lifecycle -Phase plan -Action destroy -Workload $workload -PlanDirectory $TestDrive } catch { $message = "$_" }
            $message | Should Match 'Invalid workload name|not marked as a disposable'
        }
    }

    Describe 'Workload destroy safeguards' {
        BeforeAll {
            $script:lifecycle = Join-Path $PSScriptRoot '..\..\scripts\ci\invoke-workload-lifecycle.ps1'
            $script:fixtureMarker = Join-Path $PSScriptRoot '..\..\stacks\resource-groups\my-first-static-web-app\disposable.json'
            [IO.File]::WriteAllText($script:fixtureMarker, '{ "disposable": true }')
            . (Join-Path $PSScriptRoot '..\..\scripts\ci\assert-workload-initialization.ps1')
            function New-DestroyChange($Type, $Id) {
                [pscustomobject]@{
                    address = "$Type.x"; mode = 'managed'; type = $Type
                    change = [pscustomobject]@{ actions = @('delete'); before = @{ id = $Id; name = 'my-first-static-web-app' } }
                }
            }
            function global:az {
                $global:LASTEXITCODE = 0
                if ($args[0] -eq 'account' -and $args[1] -eq 'show') { return 'sub' }
                if ($args[0] -eq 'account' -and $args[1] -eq 'get-access-token') { return 'test-token' }
                throw 'Unexpected Azure command'
            }
            function global:terraform {
                $global:LASTEXITCODE = 0
                if ($args[1] -eq 'show') { return $global:workloadTestPlan }
                if ($args[1] -eq 'apply') { $global:workloadTestApplied = $true }
            }
        }
        AfterAll {
            if (Test-Path -LiteralPath $script:fixtureMarker) { Remove-Item -LiteralPath $script:fixtureMarker -Force }
            Remove-Item Function:\az, Function:\terraform -ErrorAction SilentlyContinue
            Remove-Variable workloadTestPlan, workloadTestApplied, workloadTestResource, workloadTestExtra, workloadTestPage -Scope Global -ErrorAction SilentlyContinue
        }
        BeforeEach {
            Mock Assert-WorkloadInitialization {}
            Mock Test-Path { $true } -ParameterFilter { $LiteralPath -like '*/my-first-static-web-app/disposable.json' }
            Mock Get-Content { '{ "disposable": true }' } -ParameterFilter { $LiteralPath -like '*/my-first-static-web-app/disposable.json' }
            $script:workload = 'my-first-static-web-app'
            $script:groupId = "/subscriptions/sub/resourceGroups/$($script:workload)"
            $script:resourceId = "$($script:groupId)/providers/Microsoft.Web/sites/site"
            $global:workloadTestResource = $script:resourceId
            $global:workloadTestPlan = [pscustomobject]@{
                errored = $false
                resource_changes = @(
                    (New-DestroyChange azurerm_resource_group $script:groupId),
                    (New-DestroyChange azurerm_static_web_app $script:resourceId)
                )
            } | ConvertTo-Json -Depth 20 -Compress
            $global:workloadTestApplied = $false
            Set-Content -LiteralPath (Join-Path $TestDrive 'approved.tfplan') -Value 'plan'
            $script:digest = (Get-FileHash -LiteralPath (Join-Path $TestDrive 'approved.tfplan') -Algorithm SHA256).Hash
        }
        It 'blocks an untracked nested or extension resource in the current listing' {
            foreach ($extra in @("$($script:resourceId)/slots/staging", "$($script:resourceId)/providers/Microsoft.Authorization/locks/lock")) {
                $global:workloadTestExtra = $extra
                Mock Invoke-RestMethod { @{ value = @(@{ id = $global:workloadTestResource }, @{ id = $global:workloadTestExtra }) } }
                $message = ''
                try { & $script:lifecycle -Phase apply -Action destroy -Workload $script:workload -PlanDirectory $TestDrive -ExpectedDigest $script:digest } catch { $message = "$_" }
                $message | Should Match 'resources Terraform does not track'
                $global:workloadTestApplied | Should -Be $false
            }
        }
        It 'blocks even a matching listing when nested resources or external dependencies may be undiscovered' {
            Mock Invoke-RestMethod { @{ value = @(@{ id = $global:workloadTestResource }) } }
            $message = ''
            try { & $script:lifecycle -Phase apply -Action destroy -Workload $script:workload -PlanDirectory $TestDrive -ExpectedDigest $script:digest } catch { $message = "$_" }
            $message | Should Match 'coverage is incomplete'
            $global:workloadTestApplied | Should -Be $false
        }
        It 're-reads the group on apply rather than relying on the planning observation' {
            Mock Invoke-RestMethod { @{ value = @(@{ id = $global:workloadTestResource }) } }
            $message = ''
            try { & $script:lifecycle -Phase plan -Action destroy -Workload $script:workload -PlanDirectory $TestDrive } catch { $message = "$_" }
            $message | Should Match 'coverage is incomplete'
            $global:workloadTestExtra = "$($script:resourceId)/slots/new"
            Mock Invoke-RestMethod { @{ value = @(@{ id = $global:workloadTestResource }, @{ id = $global:workloadTestExtra }) } }
            $message = ''
            try { & $script:lifecycle -Phase apply -Action destroy -Workload $script:workload -PlanDirectory $TestDrive -ExpectedDigest $script:digest } catch { $message = "$_" }
            $message | Should Match 'resources Terraform does not track'
            $global:workloadTestApplied | Should -Be $false
        }
        It 'blocks incomplete or unavailable listings' {
            foreach ($page in @(@{}, @{ value = @(); nextLink = 'https://example.invalid/next' })) {
                $global:workloadTestPage = $page
                Mock Invoke-RestMethod { $global:workloadTestPage }
                $message = ''
                try { & $script:lifecycle -Phase apply -Action destroy -Workload $script:workload -PlanDirectory $TestDrive -ExpectedDigest $script:digest } catch { $message = "$_" }
                $message | Should Match 'complete resource group listing'
                $global:workloadTestApplied | Should -Be $false
            }
            Mock Invoke-RestMethod { throw 'Forbidden' }
            $message = ''
            try { & $script:lifecycle -Phase apply -Action destroy -Workload $script:workload -PlanDirectory $TestDrive -ExpectedDigest $script:digest } catch { $message = "$_" }
            $message | Should Match 'complete resource group listing'
            $global:workloadTestApplied | Should -Be $false
        }
        It 'rejects a saved destroy plan presented as another action' {
            foreach ($action in @('create', 'import')) {
                $message = ''
                try { & $script:lifecycle -Phase apply -Action $action -Workload $script:workload -PlanDirectory $TestDrive -ExpectedDigest $script:digest } catch { $message = "$_" }
                $message | Should Match 'Unsafe plan'
                $global:workloadTestApplied | Should -Be $false
            }
        }
        It 'allows planning but blocks valid import and create applies without trusted freshness and locking' {
            foreach ($action in @('import', 'create')) {
                $operation = if ($action -eq 'import') { 'no-op' } else { 'create' }
                $resource = @{ id = $script:groupId; name = $script:workload }
                $global:workloadTestPlan = @{
                    errored = $false
                    resource_changes = @(@{
                        address = 'azurerm_resource_group.x'; mode = 'managed'; type = 'azurerm_resource_group'
                        change = @{ actions = @($operation); before = $resource; after = $resource }
                    })
                } | ConvertTo-Json -Depth 20 -Compress
                $global:workloadTestApplied = $false
                { & $script:lifecycle -Phase plan -Action $action -Workload $script:workload -PlanDirectory $TestDrive } |
                    Should -Not -Throw
                $message = ''
                try { & $script:lifecycle -Phase apply -Action $action -Workload $script:workload -PlanDirectory $TestDrive -ExpectedDigest $script:digest } catch { $message = "$_" }
                $message | Should Match 'trusted approved baseline and protected lock'
                $global:workloadTestApplied | Should -Be $false
            }
        }
    }
}
