$script:root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
function global:az { $global:workloadExternalCalls++; throw 'Unexpected Azure invocation' }
function global:terraform { $global:workloadExternalCalls++; throw 'Unexpected Terraform invocation' }

AfterAll {
    Remove-Item Function:\az, Function:\terraform -ErrorAction SilentlyContinue
    Remove-Variable workloadExternalCalls -Scope Global -ErrorAction SilentlyContinue
}

Describe 'Workload initialization gate' {
    It 'blocks every action and phase before Azure, Terraform, or plan creation' {
        $scratch = Join-Path $TestDrive 'lifecycle'
        $scripts = Join-Path $scratch 'scripts/ci'
        $stack = Join-Path $scratch 'stacks/resource-groups/pilot'
        New-Item -ItemType Directory -Force -Path $scripts, $stack | Out-Null
        foreach ($file in @('invoke-workload-lifecycle.ps1', 'test-workload-plan.ps1', 'get-resource-group-contents.ps1', 'assert-workload-initialization.ps1')) {
            Copy-Item (Join-Path $script:root "scripts/ci/$file") $scripts
        }
        [IO.File]::WriteAllText((Join-Path $stack 'disposable.json'), '{"disposable":true}')
        $global:workloadExternalCalls = 0
        $planDirectory = Join-Path $scratch 'plan'
        foreach ($phase in @('plan', 'apply')) {
            foreach ($action in @('create', 'import', 'destroy')) {
                $message = ''
                try { & (Join-Path $scripts 'invoke-workload-lifecycle.ps1') -Phase $phase -Action $action -Workload pilot -PlanDirectory $planDirectory } catch { $message = "$_" }
                $message | Should Match 'reviewed ownership records and a per-state environment lock'
            }
        }
        $global:workloadExternalCalls | Should -Be 0
        Test-Path $planDirectory | Should -BeFalse
    }
}
