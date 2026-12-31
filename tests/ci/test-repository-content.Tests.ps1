$path = Join-Path $PSScriptRoot '..\..\scripts\ci\test-repository-content.ps1'
if (Test-Path $path) { . $path }

Describe 'Tracked sensitive artifact checks' {
    It 'blocks tracked Terraform state, plans and private templates' {
        foreach($name in @('foo/terraform.tfstate','foo/approved.tfplan','foo/dashboard-properties.private.json')) {
            (Test-RepositoryContent -TrackedFiles @($name) -ReadText {param($path) ''}).allowed | Should Be $false
        }
    }
    It 'blocks a representative synthetic credential but permits a provider lock' {
        $synthetic='-----BEGIN '+ 'PRIVATE KEY-----'
        (Test-RepositoryContent -TrackedFiles @('example.txt') -ReadText {param($path) $synthetic}).allowed | Should Be $false
        (Test-RepositoryContent -TrackedFiles @('stacks/a/.terraform.lock.hcl') -ReadText {param($path) 'provider fixture'}).allowed | Should Be $true
    }
    It 'requires review when tracked content cannot be read' {
        (Test-RepositoryContent -TrackedFiles @('example.tf') -ReadText {param($path) throw 'unavailable'}).allowed | Should Be $false
    }
}
