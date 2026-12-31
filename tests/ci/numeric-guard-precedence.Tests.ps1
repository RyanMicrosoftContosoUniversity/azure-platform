BeforeAll {
    . (Join-Path $PSScriptRoot '../../scripts/ci/get-reviewed-preview.ps1')
    . (Join-Path $PSScriptRoot '../../scripts/ci/export-reviewed-dashboard.ps1')
    . (Join-Path $PSScriptRoot '../../scripts/ci/prepare-dashboard-plan.ps1')
    . (Join-Path $PSScriptRoot '../../scripts/ci/invoke-dashboard-post-import.ps1')
    . (Join-Path $PSScriptRoot '../../scripts/ci/test-import-ledger-chain.ps1')
    . (Join-Path $PSScriptRoot 'fixtures/legacy-dashboard.ps1')
}

Describe 'Numeric type guard precedence' {
    BeforeEach {
        $script:source = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        New-LegacyDashboardFixture -Destination $script:source
        $script:files = @('main.tf','variables.tf','versions.tf','imports.tf','.terraform.lock.hcl')
        $script:tree = @($script:files | ForEach-Object { @{path="stacks/resource-groups/dashboards/$_";type='blob';mode='100644'} })
        $script:invalid = $null
        $script:numericType = 'long'
        $script:get = {
            param($uri)
            if ($uri -match '/git/commits/') { return @{sha=('a'*40);tree=@{sha=('b'*40)}} }
            if ($uri -match '/git/trees/') { return @{sha=('b'*40);truncated=$false;tree=$script:tree} }
            $name = ($uri -split '\?')[0].Split('/')[-1]
            $bytes = [IO.File]::ReadAllBytes((Join-Path $script:source $name))
            $item = @{type='file';path="stacks/resource-groups/dashboards/$name";encoding='base64';size=$bytes.Length;content=[Convert]::ToBase64String($bytes)}
            if ($script:numericType -eq 'long') { $item.size = [long]$bytes.Length }
            if ($script:invalid) { $item[$script:invalid] = 'wrong' }
            return $item
        }
        Mock Get-RecreationPreview { @{available=$true} }
    }

    It 'validates reviewed preview and export metadata with Int32 and Int64 sizes' {
        foreach ($type in @('int','long')) {
            $script:numericType = $type
            $preview = Get-ReviewedDashboardPreview -Repository 'RyanMicrosoftContosoUniversity/azure-platform' -Commit ('a'*40) -GetJson $script:get
            $preview.available | Should -BeTrue
            $destination = Join-Path $TestDrive ([guid]::NewGuid().ToString())
            { Export-ReviewedDashboardRoot -Repository 'RyanMicrosoftContosoUniversity/azure-platform' -Commit ('a'*40) -Destination $destination -GetJson $script:get } | Should -Not -Throw
            foreach ($field in @('type','path','encoding')) {
                $script:invalid = $field
                (Get-ReviewedDashboardPreview -Repository 'RyanMicrosoftContosoUniversity/azure-platform' -Commit ('a'*40) -GetJson $script:get).available | Should -BeFalse
                $destination = Join-Path $TestDrive ([guid]::NewGuid().ToString())
                { Export-ReviewedDashboardRoot -Repository 'RyanMicrosoftContosoUniversity/azure-platform' -Commit ('a'*40) -Destination $destination -GetJson $script:get } | Should -Throw
                Test-Path -LiteralPath $destination | Should -BeFalse
                $script:invalid = $null
            }
        }
    }

    It 'validates dashboard preparation metadata with Int32 and Int64 sizes' {
        $scratch = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        [void](New-Item -ItemType Directory -Path $scratch)
        $manifest = Join-Path $scratch 'manifest.json'
        [IO.File]::WriteAllText($manifest, '{}')
        $script:manifestDigest = (Get-FileHash $manifest -Algorithm SHA256).Hash.ToLowerInvariant()
        Mock Get-AuthenticatedPullRequestReview { @{PullRequest=@{};Reviews=@();ReviewsComplete=$true} }
        Mock Test-PilotReviewAuthorization { @{allowed=$true;reviewer='reviewer';digest=$script:manifestDigest} }
        Mock Test-DashboardScopeManifest { @{allowed=$true;sourceHashes=@{}} }
        Mock Test-ReviewedDashboardSource { @{allowed=$true} }
        [IO.File]::WriteAllText((Join-Path $script:source 'dashboard-properties.json'), '{}')
        $params = @{ManifestPath=$manifest;ScratchRoot=$scratch;Repository='owner/repo';PullRequestNumber=1;Commit=('a'*40);RequiredBase='develop';Environment='production';TrustedReviewers=@('reviewer');Token='fixture';GetJson=$script:get}
        foreach ($type in @('int','long')) {
            $script:numericType = $type
            (Prepare-DashboardPlan @params).allowed | Should -BeTrue
            foreach ($field in @('type','path','encoding')) {
                $script:invalid = $field
                (Prepare-DashboardPlan @params).allowed | Should -BeFalse
                $script:invalid = $null
            }
        }
    }

    It 'rejects malformed state metadata regardless of parsed integer serial' {
        foreach ($serial in @('3','2147483648')) {
            $script:body = '{"version":4,"lineage":"11111111-1111-1111-1111-111111111111","serial":'+$serial+',"resources":[]}'
            $get = { param($uri) @{status=200;content=$script:body} }
            (Get-BackendStateFingerprint -Key 'test.tfstate' -StorageGet $get).available | Should -BeTrue
            foreach ($bad in @($script:body.Replace('"version":4','"version":3'), $script:body.Replace('11111111-1111-1111-1111-111111111111','invalid'))) {
                $script:body = $bad
                (Get-BackendStateFingerprint -Key 'test.tfstate' -StorageGet $get).available | Should -BeFalse
            }
        }
    }

    It 'rejects a null anchor and accepts explicitly typed empty anchors' {
        (Test-ImportLedgerChain -Records @() -Anchor $null).valid | Should -BeFalse
        foreach ($number in @([int]0,[long]0)) {
            (Test-ImportLedgerChain -Records @() -Anchor @{sequence=$number;digest=('0'*64)}).valid | Should -BeTrue
        }
    }

    It 'rejects malformed post-import state both before and after planning' {
        $scratch = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $root = Join-Path $scratch 'root'
        [void](New-Item -ItemType Directory -Path $root -Force)
        $inputPath = Join-Path $scratch 'input.json'
        [IO.File]::WriteAllText($inputPath,'fixture')
        $script:state = @{available=$true;exists=$true;stateKey='resource-groups/dashboards.tfstate';lineage='11111111-1111-1111-1111-111111111111';serial=3L;digest=('d'*64)}
        $pending = @{kind='pending';eventId='22222222-2222-2222-2222-222222222222';stack='dashboards';state='resource-groups/dashboards.tfstate';planDigest=('a'*64)}
        $params = @{Root=$root;ScratchRoot=$scratch;InputPath=$inputPath;InputDigest=(Get-FileHash $inputPath -Algorithm SHA256).Hash.ToLowerInvariant();SourceHashes=@{fixture='test'};Pending=$pending}
        Mock Test-ReviewedDashboardSource { @{allowed=$true} }
        Mock Get-BackendKeyListing { @{complete=$true;keys=@('resource-groups/dashboards.tfstate')} }
        Mock Invoke-TerraformSavedPlan { [IO.File]::WriteAllText($PlanPath,'plan'); [IO.File]::WriteAllText($RenderingPath,'render') }
        Mock Read-TerraformPlan { @{resource_changes=@(@{mode='managed';address='azurerm_resource_group.resource_group';change=@{actions=@('no-op')}},@{mode='managed';address='azurerm_portal_dashboard.dashboard';change=@{actions=@('no-op')}})} }
        Mock Test-PostImportPlan { @{allowed=$true} }
        Mock Get-BackendStateFingerprint { $script:state.Clone() }
        foreach ($number in @([int]3,[long]3)) {
            $script:state.serial = $number
            (Invoke-DashboardPostImportVerification @params).verified | Should -BeTrue
        }
        foreach ($number in @([int]3,[long]3)) {
            $script:state.serial = $number
            foreach ($when in @('before','after')) {
                foreach ($field in @('available','exists','stateKey','lineage')) {
                    $script:reads = 0
                    $script:when = $when
                    $script:field = $field
                    Mock Get-BackendStateFingerprint {
                        $script:reads++
                        $value = $script:state.Clone()
                        if (($script:when -eq 'before' -and $script:reads -eq 1) -or ($script:when -eq 'after' -and $script:reads -eq 2)) {
                            $value[$script:field] = if ($script:field -in @('available','exists')) { $false } else { 'invalid' }
                        }
                        $value
                    }
                    (Invoke-DashboardPostImportVerification @params).verified | Should -BeFalse
                }
            }
        }
    }
}
