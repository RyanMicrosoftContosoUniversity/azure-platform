. (Join-Path $PSScriptRoot '..\..\scripts\inventory\get-export-coverage.ps1')

Describe 'Export coverage reconciliation' {
    It 'counts mapped blocks but does not grant adoption' {
        $mapping = @(@{ id='/subscriptions/s/a'; resource_type='azurerm_example'; resource_name='one' })
        $result = Get-FoundationExportCoverage -Mappings $mapping -Hcl 'resource "azurerm_example" "one" {}'
        $result.mappedCount | Should Be 1
        $result.generatedCount | Should Be 1
        $result.allMappedBlocksPresent | Should Be $true
        $result.eligibleForAdoption | Should Be $false
    }

    It 'reports missing and unmapped generated addresses even if export exited successfully' {
        $mapping = @(@{ id='/subscriptions/s/a'; resource_type='azurerm_example'; resource_name='one' })
        $result = Get-FoundationExportCoverage -Mappings $mapping -Hcl 'resource "azurerm_example" "other" {}'
        $result.allMappedBlocksPresent | Should Be $false
        $result.missingAddresses[0] | Should Be 'azurerm_example.one'
        @($result.issues | Where-Object code -eq 'unmapped-generated-address').Count | Should Be 1
    }

    It 'fails closed for duplicate mappings, duplicate blocks, skipped IDs and heredocs' {
        $mapping = @(
            @{ id='/subscriptions/s/a'; resource_type='azurerm_example'; resource_name='one' },
            @{ id='/subscriptions/s/b'; resource_type='azurerm_example'; resource_name='one' }
        )
        $hcl = "resource `"azurerm_example`" `"one`" {}`nresource `"azurerm_example`" `"one`" {}`ntext = <<EOT`nEOT"
        $result = Get-FoundationExportCoverage -Mappings $mapping -Hcl $hcl -SkippedIds @('/subscriptions/s/a')
        $result.allMappedBlocksPresent | Should Be $false
        $result.skippedCount | Should Be 1
        foreach ($code in @('duplicate-mapped-address','duplicate-generated-address','heredoc-requires-manual-review')) {
            @($result.issues | Where-Object code -eq $code).Count | Should Be 1
        }
    }

    It 'treats addresses as case-sensitive and refuses to certify empty exports' {
        $mapping = @(@{ id='/subscriptions/s/a'; resource_type='azurerm_example'; resource_name='one' })
        $result = Get-FoundationExportCoverage -Mappings $mapping -Hcl 'resource "azurerm_example" "ONE" {}'
        $result.allMappedBlocksPresent | Should Be $false
        $result.missingAddresses[0] | Should Be 'azurerm_example.one'
        (Get-FoundationExportCoverage -Mappings @() -Hcl '').allMappedBlocksPresent | Should Be $false
    }
}
