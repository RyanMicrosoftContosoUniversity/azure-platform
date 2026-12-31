. (Join-Path $PSScriptRoot '..\..\scripts\ci\export-reviewed-dashboard.ps1')
. (Join-Path $PSScriptRoot 'fixtures\legacy-dashboard.ps1')

Describe 'Exact reviewed dashboard source export' {
    BeforeEach {
        $script:destination=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        $script:source=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        New-LegacyDashboardFixture -Destination $script:source
        $script:files=@('main.tf','variables.tf','versions.tf','imports.tf','.terraform.lock.hcl')
        $script:tree=@($script:files | ForEach-Object {@{path="stacks/resource-groups/dashboards/$_";type='blob';mode='100644'}})
        $script:get={param($uri)
            if ($uri -match '/git/commits/') {return @{sha=('a'*40);tree=@{sha=('b'*40)}}}
            if ($uri -match '/git/trees/') {return @{sha=('b'*40);truncated=$false;tree=$script:tree}}
            $name=($uri -split '\?')[0].Split('/')[-1];$bytes=[IO.File]::ReadAllBytes((Join-Path $script:source $name))
            @{type='file';path="stacks/resource-groups/dashboards/$name";encoding='base64';size=$bytes.Length;content=[Convert]::ToBase64String($bytes)}
        }
    }
    It 'exports the exact complete reviewed dashboard configuration into a new isolated directory' {
        $result=Export-ReviewedDashboardRoot -Repository 'RyanMicrosoftContosoUniversity/azure-platform' -Commit ('a'*40) -Destination $script:destination -GetJson $script:get
        $result.commit | Should Be ('a'*40);$result.tree | Should Be ('b'*40)
        foreach($file in $script:files){Test-Path -LiteralPath (Join-Path $script:destination $file) | Should Be $true}
        @(Get-ChildItem -LiteralPath $script:destination -Force).Count | Should Be 5
    }
    It 'rejects incomplete trees, unreviewed configuration and symbolic links without leaving output' {
        foreach($scenario in @('truncated','extra','symlink')) {
            $tree=$script:tree
            if($scenario -eq 'extra'){$tree+=@(@{path='stacks/resource-groups/dashboards/extra.tf';type='blob';mode='100644'})}
            if($scenario -eq 'symlink'){$tree+=@(@{path='stacks/resource-groups/dashboards/link';type='blob';mode='120000'})}
            $get={param($uri) if($uri -match '/git/commits/'){return @{sha=('a'*40);tree=@{sha=('b'*40)}}};if($uri -match '/git/trees/'){return @{sha=('b'*40);truncated=($scenario -eq 'truncated');tree=$tree}};throw 'unexpected request'}
            $failed=$false;try {Export-ReviewedDashboardRoot -Repository 'RyanMicrosoftContosoUniversity/azure-platform' -Commit ('a'*40) -Destination $script:destination -GetJson $get} catch {$failed=$true}
            $failed | Should Be $true;Test-Path -LiteralPath $script:destination | Should Be $false
        }
    }
    It 'does not overwrite existing output or allow an untrusted repository' {
        [void](New-Item -ItemType Directory -Path $script:destination)
        $sentinel=Join-Path $script:destination 'sentinel';[IO.File]::WriteAllText($sentinel,'preserve')
        $failed=$false;try {Export-ReviewedDashboardRoot -Repository 'RyanMicrosoftContosoUniversity/azure-platform' -Commit ('a'*40) -Destination $script:destination -GetJson $script:get} catch {$failed=$true}
        $failed | Should Be $true;[IO.File]::ReadAllText($sentinel) | Should Be 'preserve'
        $failed=$false;try {Export-ReviewedDashboardRoot -Repository 'other/repo' -Commit ('a'*40) -Destination (Join-Path $TestDrive 'no-export') -GetJson $script:get} catch {$failed=$true}
        $failed | Should Be $true
    }
}
