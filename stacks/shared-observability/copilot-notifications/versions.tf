terraform {
  required_version = "= 1.13.4"

  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.0"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "= 4.80.0"
    }
  }

  backend "azurerm" {
    resource_group_name  = "terraform-foundation-rg"
    storage_account_name = "terraformsaeheus2"
    container_name       = "tf-state-container"
    key                  = "external-needs-home/copilot-notifications.tfstate"
    use_azuread_auth     = true
  }
}

provider "azapi" {
  subscription_id = var.subscription_id
}

provider "azuread" {}

provider "azurerm" {
  subscription_id                 = var.subscription_id
  resource_provider_registrations = "none"
  features {}
}
