terraform {
  required_version = "= 1.13.4"

  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = "= 2.14.0"
    }
  }

  backend "azurerm" {
    resource_group_name  = "terraform-foundation-rg"
    storage_account_name = "terraformsaeheus2"
    container_name       = "tf-state-container"
    use_azuread_auth     = true
  }
}

variable "subscription_id" {
  type     = string
  nullable = false
}

provider "azapi" {
  subscription_id = var.subscription_id
}
