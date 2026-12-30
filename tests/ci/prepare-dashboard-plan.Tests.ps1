. (Join-Path $PSScriptRoot '..\..\scripts\ci\prepare-dashboard-plan.ps1')

Describe 'Trusted dashboard plan preparation' {
    BeforeEach {
        $script:source=Join-Path $PSScriptRoot '..\..\stacks\resource-groups\dashboards'
        $script:files=@('main.tf','variables.tf','versions.tf','imports.tf','.terraform.lock.hcl','dashboard-properties.json')
        $script:hashes=@{}
        foreach($file in $script:files){$script:hashes[$file]=(Get-FileHash (Join-Path $script:source $file) -Algorithm SHA256).Hash.ToLowerInvariant()}
        $script:manifestPath=Join-Path $TestDrive ([guid]::NewGuid().ToString('N')+'.json')
        $sub='00000000-0000-0000-0000-000000000001';$group="/subscriptions/$sub/resourceGroups/dashboards"
        $script:manifest=@{subscriptionId=$sub;stateKey='resource-groups/dashboards.tfstate';environment='production';ownerReviewer='reviewer';resourceIds=@($group,"$group/providers/Microsoft.Portal/dashboards/7618d74a-144e-4c58-a008-468223e78176");externalDataFactoryId="/subscriptions/$sub/resourceGroups/external/providers/Microsoft.DataFactory/factories/example";inputIdentity='dashboard-input-v1';inputDigest=('c'*64);sourceHashes=$script:hashes;scopeComplete=$true;ownershipReviewComplete=$true;dependenciesComplete=$true}
        [IO.File]::WriteAllText($script:manifestPath,($script:manifest | ConvertTo-Json -Depth 10 -Compress))
        $script:sha='a'*40
        Mock Get-AuthenticatedPullRequestReview {[pscustomobject]@{PullRequest=@{};Reviews=@();ReviewsComplete=$true}}
        Mock Test-PilotReviewAuthorization {[pscustomobject]@{allowed=$true;reviewer='reviewer';digest=(Get-FileHash $script:manifestPath -Algorithm SHA256).Hash.ToLowerInvariant()}}
        $script:get={param($uri)
            if($uri -match '/git/commits/'){return @{sha=$script:sha;tree=@{sha=('b'*40)}}}
            $name=($uri -split '/contents/stacks/resource-groups/dashboards/')[1] -split '\?ref=' | Select-Object -First 1
            $bytes=[IO.File]::ReadAllBytes((Join-Path $script:source $name))
            @{type='file';path="stacks/resource-groups/dashboards/$name";encoding='base64';size=$bytes.Length;content=[Convert]::ToBase64String($bytes)}
        }
        $script:scratch=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'));[void](New-Item -ItemType Directory -Path $script:scratch)
        $script:parameters=@{ManifestPath=$script:manifestPath;ScratchRoot=$script:scratch;Repository='owner/repo';PullRequestNumber=5;Commit=$script:sha;RequiredBase='develop';Environment='production';TrustedReviewers=@('reviewer');Token='fixture';GetJson=$script:get}
    }
    It 'prepares only the reviewed source bytes in a private directory' {
        $result=Prepare-DashboardPlan @script:parameters
        $result.allowed | Should Be $true
        $result.tree | Should Be ('b'*40)
        (Test-ReviewedDashboardSource -Root $result.root -ExpectedHashes $script:hashes).allowed | Should Be $true
        $result.manifestDigest | Should Be ((Get-FileHash $script:manifestPath -Algorithm SHA256).Hash.ToLowerInvariant())
    }
    It 'rejects unapproved scope and changed source bytes' {
        Mock Test-PilotReviewAuthorization {[pscustomobject]@{allowed=$false}}
        (Prepare-DashboardPlan @script:parameters).allowed | Should Be $false
        Mock Test-PilotReviewAuthorization {[pscustomobject]@{allowed=$true;reviewer='reviewer';digest=(Get-FileHash $script:manifestPath -Algorithm SHA256).Hash.ToLowerInvariant()}}
        $script:manifest.scopeComplete=$false
        [IO.File]::WriteAllText($script:manifestPath,($script:manifest | ConvertTo-Json -Depth 10 -Compress))
        (Prepare-DashboardPlan @script:parameters).allowed | Should Be $false
        $script:manifest.scopeComplete=$true;$script:manifest.sourceHashes['main.tf']='0'*64
        [IO.File]::WriteAllText($script:manifestPath,($script:manifest | ConvertTo-Json -Depth 10 -Compress))
        (Prepare-DashboardPlan @script:parameters).allowed | Should Be $false
        @(Get-ChildItem -LiteralPath $script:scratch -Filter 'dashboard-reviewed-*').Count | Should Be 0
    }
    It 'rejects the wrong owner, environment or resource scope' {
        foreach($change in @(@{ownerReviewer='other'},@{environment='test'},@{resourceIds=@('/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/other')})){
            $manifest=$script:manifest.Clone();foreach($key in $change.Keys){$manifest[$key]=$change[$key]}
            [IO.File]::WriteAllText($script:manifestPath,($manifest | ConvertTo-Json -Depth 10 -Compress))
            (Prepare-DashboardPlan @script:parameters).allowed | Should Be $false
        }
    }
}
