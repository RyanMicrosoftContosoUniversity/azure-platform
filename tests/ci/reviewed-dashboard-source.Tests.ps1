. (Join-Path $PSScriptRoot '..\..\scripts\ci\test-reviewed-dashboard-source.ps1')
. (Join-Path $PSScriptRoot 'fixtures\legacy-dashboard.ps1')

Describe 'Reviewed dashboard source integrity' {
    BeforeEach {
        $script:root=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'));[void](New-Item -ItemType Directory -Path $script:root)
        New-LegacyDashboardFixture -Destination $script:root
    }
    It 'accepts only the exact reviewed configuration and lock' {
        (Test-ReviewedDashboardSource -Root $script:root).allowed | Should Be $true
        [IO.File]::AppendAllText((Join-Path $script:root 'main.tf'),"`n# changed")
        (Test-ReviewedDashboardSource -Root $script:root).allowed | Should Be $false
    }
    It 'rejects extra, missing or nested configuration' {
        [IO.File]::WriteAllText((Join-Path $script:root 'extra.tf'),'')
        (Test-ReviewedDashboardSource -Root $script:root).allowed | Should Be $false
        Remove-Item -LiteralPath (Join-Path $script:root 'extra.tf')
        Remove-Item -LiteralPath (Join-Path $script:root 'imports.tf')
        (Test-ReviewedDashboardSource -Root $script:root).allowed | Should Be $false
    }
    It 'rejects the unreviewed AzureRM dashboard draft' {
        $draft=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'));[void](New-Item -ItemType Directory -Path $draft)
        $source=Join-Path $PSScriptRoot '..\..\stacks\resource-groups\dashboards'
        foreach($file in @('main.tf','variables.tf','versions.tf','imports.tf','.terraform.lock.hcl')){Copy-Item -LiteralPath (Join-Path $source $file) -Destination (Join-Path $draft $file)}
        (Test-ReviewedDashboardSource -Root $draft).allowed | Should Be $false
    }
    It 'checks every export-derived source file against explicitly supplied review hashes' {
        $draft=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'));[void](New-Item -ItemType Directory -Path $draft)
        $source=Join-Path $PSScriptRoot '..\..\stacks\resource-groups\dashboards'
        $hashes=@{}
        foreach($file in @('main.tf','variables.tf','versions.tf','imports.tf','.terraform.lock.hcl','dashboard-properties.json')){
            Copy-Item -LiteralPath (Join-Path $source $file) -Destination (Join-Path $draft $file)
            $hashes[$file]=(Get-FileHash (Join-Path $draft $file) -Algorithm SHA256).Hash.ToLowerInvariant()
        }
        (Test-ReviewedDashboardSource -Root $draft -ExpectedHashes $hashes).allowed | Should Be $true
        [IO.File]::AppendAllText((Join-Path $draft 'dashboard-properties.json'),' ')
        (Test-ReviewedDashboardSource -Root $draft -ExpectedHashes $hashes).allowed | Should Be $false
        $hashes.Remove('dashboard-properties.json')
        (Test-ReviewedDashboardSource -Root $draft -ExpectedHashes $hashes).allowed | Should Be $false
    }
}
