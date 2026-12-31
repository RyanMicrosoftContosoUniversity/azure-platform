BeforeAll {
    . (Join-Path $PSScriptRoot '../../scripts/ci/test-backend-key.ps1')
}

Describe 'Backend key case sensitivity' {
    BeforeEach {
        $script:backend = @{ account = 'terraformsaeheus2'; container = 'tf-state-container'; key = 'resource-groups/pilot.tfstate' }
        $script:lower = 'resource-groups/pilot.tfstate'
        $script:upper = 'resource-groups/Pilot.tfstate'
        $script:assignment = @{ stack = 'pilot'; key = $script:lower; verified = $true }
    }

    It 'requires the exact listed key and verified assignment for adoption' {
        $listing = @{ complete = $true; keys = @($script:lower) }
        (Test-BackendKey -Backend $script:backend -Stack 'PILOT' -Assignments @($script:assignment) -Listing $listing -Mode adopted).allowed | Should -BeTrue
        $script:backend.key = $script:upper
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @($script:assignment) -Listing $listing -Mode adopted).allowed | Should -BeFalse
        $listing.keys = @($script:lower, $script:upper)
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @($script:assignment) -Listing $listing -Mode adopted).allowed | Should -BeFalse
    }

    It 'accepts an exact verified owner even when a differently cased blob exists' {
        $listing = @{ complete = $true; keys = @($script:lower, $script:upper) }
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @($script:assignment) -Listing $listing -Mode adopted).allowed | Should -BeTrue
        $script:assignment.stack = 'other'
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @($script:assignment) -Listing $listing -Mode adopted).allowed | Should -BeFalse
    }

    It 'checks new-key collisions by exact case' {
        $listing = @{ complete = $true; keys = @($script:upper) }
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @() -Listing $listing -Mode new).allowed | Should -BeTrue
        $listing.keys += $script:lower
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @() -Listing $listing -Mode new).allowed | Should -BeFalse
    }

    It 'preserves differently cased assignments in a stack key set' {
        $listing = @{ complete = $true; keys = @($script:lower) }
        $second = @{ stack = 'PILOT'; key = $script:upper; verified = $true }
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @($script:assignment, $second) -Listing $listing -Mode adopted).allowed | Should -BeFalse
        $second.stack = 'other'
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @($script:assignment, $second) -Listing $listing -Mode adopted).allowed | Should -BeTrue
    }

    It 'rejects duplicate assignments and conflicting owners for the exact key' {
        $listing = @{ complete = $true; keys = @($script:lower) }
        $duplicate = @{ stack = 'PILOT'; key = $script:lower; verified = $true }
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @($script:assignment, $duplicate) -Listing $listing -Mode adopted).allowed | Should -BeFalse
        $duplicate.stack = 'other'
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @($script:assignment, $duplicate) -Listing $listing -Mode adopted).allowed | Should -BeFalse
    }

    It 'continues to reject unavailable listings, invalid evidence and an incorrect backend' {
        $listing = @{ complete = $false; keys = @() }
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @() -Listing $listing -Mode new).allowed | Should -BeFalse
        $listing.complete = $true
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @($script:assignment) -Listing $listing -Mode new).allowed | Should -BeFalse
        $listing.keys = @($script:lower)
        $script:assignment.verified = 'true'
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @($script:assignment) -Listing $listing -Mode adopted).allowed | Should -BeFalse
        $script:backend.account = 'otheraccount'
        (Test-BackendKey -Backend $script:backend -Stack 'pilot' -Assignments @() -Listing $listing -Mode new).allowed | Should -BeFalse
    }
}
