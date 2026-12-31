Describe 'Disposable test stack candidate' {
    BeforeAll {
        $script:root = Join-Path $PSScriptRoot '..\..\stacks\resource-groups\disposable-test'
    }

    It 'defines only the proposed resource group and empty storage account scope' {
        $main = Get-Content -Raw -LiteralPath (Join-Path $script:root 'main.tf')
        $main | Should Match 'resource "azurerm_resource_group" "disposable"'
        $main | Should Match 'resource "azurerm_storage_account" "disposable"'
        $main | Should Match 'prevent_destroy = true'
        $main | Should Not Match 'virtual_network|private_endpoint|dns_|bastion|data_factory|fabric|capacity'
    }

    It 'remains inactive and parameterizes its unique storage account name' {
        Test-Path -LiteralPath (Join-Path $script:root 'disposable.json') | Should Be $false
        $variables = Get-Content -Raw -LiteralPath (Join-Path $script:root 'variables.tf')
        $variables | Should Match 'variable "storage_account_name"'
        $variables | Should Match '\^\[a-z0-9\]\+\$'
    }

    It 'uses the reviewed Terraform and existing backend versions' {
        $versions = Get-Content -Raw -LiteralPath (Join-Path $script:root 'versions.tf')
        $versions | Should Match 'required_version = "= 1\.13\.4"'
        $versions | Should Match 'version = "4\.80\.0"'
        $versions | Should Match 'storage_account_name = "terraformsaeheus2"'
        $versions | Should Match 'container_name       = "tf-state-container"'
    }
}
