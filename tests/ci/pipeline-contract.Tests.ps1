$path = Join-Path $PSScriptRoot '..\..\scripts\ci\invoke-approved-deployment.ps1'
if (Test-Path $path) { . $path }

Describe 'Protected deployment contract' {
    BeforeEach {
        $script:calls = [System.Collections.Generic.List[string]]::new()
        $script:context = @{ trusted=$true; merged=$true; approved=$true; compatible=$true; state='state-a'; artifact='run-42/approved.tfplan' }
        $script:lockFile = Join-Path $TestDrive 'state-lock'
        $script:lock = { param($context) $script:calls.Add('lock'); [IO.File]::Open($script:lockFile, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None) }
        $script:check = { param($context) $script:calls.Add('check'); $true }
        $script:apply = { param($artifact) $script:calls.Add("apply:$artifact") }
    }
    It 'applies only the approved artifact after serialization and checks' {
        Invoke-ApprovedDeployment -Context $script:context -AcquireLock $script:lock -Check $script:check -Apply $script:apply
        ($script:calls -join ',') | Should Be 'lock,check,apply:run-42/approved.tfplan'
    }
    It 'blocks unmerged, unapproved, incompatible and untrusted contexts before applying' {
        foreach($change in @(@{trusted=$false},@{merged=$false},@{approved=$false},@{compatible=$false})) {
            $context=$script:context.Clone();foreach($key in $change.Keys){$context[$key]=$change[$key]};$script:calls.Clear()
            try { Invoke-ApprovedDeployment -Context $context -AcquireLock $script:lock -Check $script:check -Apply $script:apply } catch {}
            @($script:calls | Where-Object {$_ -like 'apply:*'}).Count | Should Be 0
            if (-not $context.trusted) { $script:calls.Count | Should Be 0 }
        }
    }
    It 'blocks apply when the state lock or a safety check fails' {
        foreach($failure in @('lock','check')) {
            $script:calls.Clear()
            $lock={param($context) $script:calls.Add('lock'); if ($failure -eq 'lock') { return $null }; [IO.File]::Open($script:lockFile, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)}
            $check={param($context) $script:calls.Add('check'); $failure -ne 'check'}
            try { Invoke-ApprovedDeployment -Context $script:context -AcquireLock $lock -Check $check -Apply $script:apply } catch {}
            @($script:calls | Where-Object {$_ -like 'apply:*'}).Count | Should Be 0
        }
    }
    It 'holds the lock while checking and applying and releases it after failure' {
        $check={param($context) $script:calls.Add('check'); $blocked=$false; try { $other=[IO.File]::Open($script:lockFile,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None); $other.Dispose() } catch { $blocked=$true }; if (-not $blocked) { throw 'Lock was not held.' }; $true}
        $apply={param($artifact) $script:calls.Add('apply'); throw 'apply failed'}
        $failed=$false;try { Invoke-ApprovedDeployment -Context $script:context -AcquireLock $script:lock -Check $check -Apply $apply } catch {$failed=$true}
        $failed | Should Be $true
        ($script:calls -join ',') | Should Be 'lock,check,apply'
        $after=[IO.File]::Open($script:lockFile,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None);$after.Dispose()
    }
    It 'persists a pending event before import and verifies afterward while locked' {
        $script:context.import=$true
        $pending={param($context) $script:calls.Add('pending'); $true}
        $verify={param($context) $script:calls.Add('verify'); $true}
        Invoke-ApprovedDeployment -Context $script:context -AcquireLock $script:lock -Check $script:check -Apply $script:apply -WritePendingImport $pending -VerifyImport $verify
        ($script:calls -join ',') | Should Be 'lock,check,pending,apply:run-42/approved.tfplan,verify'
    }
    It 'does not apply when pending import persistence fails' {
        $script:context.import=$true
        $pending={param($context) $script:calls.Add('pending'); $false}
        $verify={param($context) $script:calls.Add('verify'); $true}
        $failed=$false; try { Invoke-ApprovedDeployment -Context $script:context -AcquireLock $script:lock -Check $script:check -Apply $script:apply -WritePendingImport $pending -VerifyImport $verify } catch { $failed=$true }
        $failed | Should Be $true
        ($script:calls -join ',') | Should Be 'lock,check,pending'
    }
    It 'holds the state lock through interrupted verification and releases it after failure' {
        $script:context.import=$true
        $pending={param($context) $script:calls.Add('pending'); $true}
        $verify={param($context) $script:calls.Add('verify'); $blocked=$false; try {$other=[IO.File]::Open($script:lockFile,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None);$other.Dispose()} catch {$blocked=$true}; if(-not $blocked){throw 'Lock was not held.'}; throw 'verification interrupted'}
        $failed=$false; try { Invoke-ApprovedDeployment -Context $script:context -AcquireLock $script:lock -Check $script:check -Apply $script:apply -WritePendingImport $pending -VerifyImport $verify } catch { $failed=$true }
        $failed | Should Be $true
        ($script:calls -join ',') | Should Be 'lock,check,pending,apply:run-42/approved.tfplan,verify'
        $after=[IO.File]::Open($script:lockFile,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None);$after.Dispose()
    }
    It 'fails closed on missing import steps, ambiguous callbacks and context substitution' {
        $script:context.import=$true
        $failed=$false;try {Invoke-ApprovedDeployment -Context $script:context -AcquireLock $script:lock -Check $script:check -Apply $script:apply} catch {$failed=$true}
        $failed | Should Be $true; $script:calls.Count | Should Be 0
        $script:context.import=$false
        $badCheck={param($context) 'false'}
        $failed=$false;try {Invoke-ApprovedDeployment -Context $script:context -AcquireLock $script:lock -Check $badCheck -Apply $script:apply} catch {$failed=$true}
        $failed | Should Be $true; @($script:calls | Where-Object {$_ -like 'apply:*'}).Count | Should Be 0
        $change={param($context) $context.artifact='substituted'; $true}
        $failed=$false;try {Invoke-ApprovedDeployment -Context $script:context -AcquireLock $script:lock -Check $change -Apply $script:apply} catch {$failed=$true}
        $failed | Should Be $true; @($script:calls | Where-Object {$_ -like 'apply:*'}).Count | Should Be 0
    }
    It 'rejects changed authorization or import context after acquiring the lock' {
        foreach($key in @('trusted','merged','approved','compatible','import')) {
            $context=$script:context.Clone()
            $change={param($ctx) if($key -eq 'import') {$ctx.import=$true} else {$ctx[$key]=$false}; $true}
            $script:calls.Clear(); $failed=$false
            try { Invoke-ApprovedDeployment -Context $context -AcquireLock $script:lock -Check $change -Apply $script:apply } catch {$failed=$true}
            $failed | Should Be $true
            @($script:calls | Where-Object {$_ -like 'apply:*'}).Count | Should Be 0
        }
    }
}
