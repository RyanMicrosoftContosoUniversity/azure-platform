. (Join-Path $PSScriptRoot '..\..\scripts\ci\github-checkout-token.ps1')

Describe 'GitHub service-connection checkout token' {
    BeforeEach {
        $script:repository=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'));[void](New-Item -ItemType Directory -Path $script:repository)
        & git -C $script:repository init -q
        if($LASTEXITCODE -ne 0){throw 'Fixture repository initialization failed.'}
        & git -C $script:repository remote add origin 'https://github.com/RyanMicrosoftContosoUniversity/azure-platform.git'
        $script:key='http.https://github.com/RyanMicrosoftContosoUniversity/azure-platform.git.extraheader'
        $script:token='ghs_synthetic_token_12345678901234567890'
        $header='AUTHORIZATION: basic '+[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("x-access-token:$script:token"))
        & git -C $script:repository config --local --add $script:key $header
        & git -C $script:repository config --local 'user.name' 'fixture'
    }
    It 'reads the single checkout token and removes only its GitHub header' {
        (Get-CheckoutGitHubToken -RepositoryPath $script:repository) | Should Be $script:token
        Clear-CheckoutGitHubToken -RepositoryPath $script:repository
        $header=@(& git -C $script:repository config --local --get-all $script:key 2>$null)
        $header.Count | Should Be 0
        (& git -C $script:repository config --local --get user.name) | Should Be 'fixture'
    }
    It 'rejects duplicate or malformed authorization headers' {
        & git -C $script:repository config --local --add $script:key 'AUTHORIZATION: basic invalid'
        $failed=$false;try {Get-CheckoutGitHubToken -RepositoryPath $script:repository} catch {$failed=$true}
        $failed | Should Be $true
        Clear-CheckoutGitHubToken -RepositoryPath $script:repository
        $failed=$false;try {Get-CheckoutGitHubToken -RepositoryPath $script:repository} catch {$failed=$true}
        $failed | Should Be $true
    }
    It 'rejects a token attached to another repository origin' {
        & git -C $script:repository remote set-url origin 'https://github.com/other/repo.git'
        $failed=$false;try {Get-CheckoutGitHubToken -RepositoryPath $script:repository} catch {$failed=$true}
        $failed | Should Be $true
    }
    It 'uses the protected checkout token only before the disabled Azure step' {
        $yaml=Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '..\..\pipelines\terraform-plan.yml')
        ($yaml -match 'persistCredentials:\s*true') | Should Be $true
        $acquire=$yaml.IndexOf('Get-CheckoutGitHubToken');$clear=$yaml.IndexOf('Clear-CheckoutGitHubToken');$disabled=$yaml.IndexOf('Trusted planning remains disabled');$azure=$yaml.IndexOf('AzureCLI@2')
        ($acquire -ge 0 -and $clear -gt $acquire -and $disabled -gt $clear -and $azure -gt $disabled) | Should Be $true
        ($yaml -notmatch 'terraform-foundation-github-review-token.txt') | Should Be $true
    }
}
