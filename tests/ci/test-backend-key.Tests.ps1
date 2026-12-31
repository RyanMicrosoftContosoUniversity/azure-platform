$path = Join-Path $PSScriptRoot '..\..\scripts\ci\test-backend-key.ps1'
if (Test-Path $path) { . $path }

Describe 'Backend key preflight' {
    BeforeEach {
        $script:backend = @{ account = 'terraformsaeheus2'; container = 'tf-state-container'; key = 'resource-groups/pilot.tfstate' }
        $script:listing = @{ complete = $true; keys = @('other.tfstate') }
    }
    It 'allows an unused key and a verified adopted key belonging to the same stack' {
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @() -Listing $script:listing -Mode 'new').allowed | Should Be $true
        $listing = @{ complete = $true; keys = @($script:backend.key) }
        $assignment = @{ stack = 'pilot'; key = $script:backend.key; verified = $true }
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @($assignment) -Listing $listing -Mode 'adopted').allowed | Should Be $true
    }
    It 'rejects collisions, duplicate ownership, an unavailable listing and wrong backend' {
        $collision = @{ complete = $true; keys = @($script:backend.key) }
        $duplicate = @(@{ stack='pilot'; key=$script:backend.key; verified=$true }, @{ stack='other'; key=$script:backend.key; verified=$true })
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @() -Listing $collision -Mode 'new').allowed | Should Be $false
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments $duplicate -Listing $collision -Mode 'adopted').allowed | Should Be $false
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @() -Listing @{ complete=$false } -Mode 'new').allowed | Should Be $false
        $wrong=$script:backend.Clone(); $wrong.account='otheraccount'
        (Test-BackendKey -Backend $wrong -Stack 'pilot' -Assignments @() -Listing $script:listing -Mode 'new').allowed | Should Be $false
        $previouslyAdopted=@(@{stack='pilot';key=$script:backend.key;verified=$true})
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments $previouslyAdopted -Listing $script:listing -Mode 'new').allowed | Should Be $false
    }
    It 'rejects duplicate records and non-boolean verification evidence' {
        $listing=@{complete=$true;keys=@($script:backend.key)}
        $assignment=@{stack='pilot';key=$script:backend.key;verified=$true}
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @($assignment,$assignment) -Listing $listing -Mode 'adopted').allowed | Should Be $false
        $assignment.verified='true'
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @($assignment) -Listing $listing -Mode 'adopted').allowed | Should Be $false
        $listing.complete='true'
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @() -Listing $listing -Mode 'new').allowed | Should Be $false
    }
    It 'compares blob keys case-sensitively' {
        $listing = @{ complete = $true; keys = @('resource-groups/Pilot.tfstate') }
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @() -Listing $listing -Mode 'new').allowed | Should Be $true
        $listing = @{ complete = $true; keys = @($script:backend.key) }
        $assignment = @{ stack = 'Pilot'; key = 'resource-groups/Pilot.tfstate'; verified = $true }
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @($assignment) -Listing $listing -Mode 'adopted').allowed | Should Be $false
    }
}
