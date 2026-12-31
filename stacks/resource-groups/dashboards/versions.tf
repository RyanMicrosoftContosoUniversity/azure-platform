terraform {
  required_version = "= 1.13.4"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "4.80.0"
    }
  }

  backend "azurerm" {
    resource_group_name  = "terraform-foundation-rg"
    storage_account_name = "terraformsaeheus2"
    container_name       = "tf-state-container"
    use_azuread_auth     = true
  }
}

provider "azurerm" {
  features {}

  subscription_id                 = var.subscription_id
  resource_provider_registrations = "none"
}
