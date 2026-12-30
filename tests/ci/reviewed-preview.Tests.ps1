. (Join-Path $PSScriptRoot '..\..\scripts\ci\get-reviewed-preview.ps1')
. (Join-Path $PSScriptRoot 'fixtures\legacy-dashboard.ps1')

Describe 'Reviewed revision preview source' {
    BeforeEach {
        $script:requests=@()
        $script:source=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        New-LegacyDashboardFixture -Destination $script:source
        $script:get={param($uri)
            $script:requests+=@($uri)
            $name=($uri -split '\?')[0].Split('/')[-1]
            $bytes=[IO.File]::ReadAllBytes((Join-Path $script:source $name))
            @{type='file';path="stacks/resource-groups/dashboards/$name";encoding='base64';size=$bytes.Length;content=[Convert]::ToBase64String($bytes)}
        }
        Mock Get-RecreationPreview { [pscustomobject]@{available=$true;artifactKind='preview';createCount=2} }
    }
    It 'retrieves only dashboard inputs at the exact reviewed commit' {
        $result=Get-ReviewedDashboardPreview -Repository 'RyanMicrosoftContosoUniversity/azure-platform' -Commit ('a'*40) -GetJson $script:get
        $result.available | Should Be $true
        $script:requests.Count | Should Be 3
        @($script:requests | Where-Object {$_ -notlike "*?ref=$('a'*40)"}).Count | Should Be 0
        Assert-MockCalled Get-RecreationPreview -Times 1 -Exactly -Scope It
    }
    It 'fails closed for malformed source, failed requests or an invalid revision' {
        foreach($get in @({param($uri) @{type='symlink';path='wrong';encoding='base64';size=1;content='eA=='}},{param($uri) throw 'not found'})) {
            (Get-ReviewedDashboardPreview -Repository 'RyanMicrosoftContosoUniversity/azure-platform' -Commit ('a'*40) -GetJson $get).available | Should Be $false
        }
        (Get-ReviewedDashboardPreview -Repository 'other/repo' -Commit ('a'*40) -GetJson $script:get).available | Should Be $false
        (Get-ReviewedDashboardPreview -Repository 'RyanMicrosoftContosoUniversity/azure-platform' -Commit 'main' -GetJson $script:get).available | Should Be $false
        Assert-MockCalled Get-RecreationPreview -Times 0 -Exactly -Scope It
    }
    It 'keeps optional preview after code review and before the disabled Azure planning step' {
        $yaml=Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '..\..\pipelines\terraform-plan.yml')
        $review=$yaml.IndexOf('assert-trusted-revision.ps1');$preview=$yaml.IndexOf('Get-ReviewedDashboardPreview');$disabled=$yaml.IndexOf('Trusted planning remains disabled');$azure=$yaml.IndexOf('AzureCLI@2')
        ($review -ge 0 -and $preview -gt $review -and $disabled -gt $preview -and $azure -gt $disabled) | Should Be $true
    }
}
