resource "azurerm_resource_group" "disposable" {
  name     = "disposable-test-rg"
  location = var.location

  lifecycle {
    prevent_destroy = true
  }
}

resource "azurerm_storage_account" "disposable" {
  name                     = var.storage_account_name
  resource_group_name      = azurerm_resource_group.disposable.name
  location                 = azurerm_resource_group.disposable.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"

  shared_access_key_enabled = false

  lifecycle {
    prevent_destroy = true
  }
}
