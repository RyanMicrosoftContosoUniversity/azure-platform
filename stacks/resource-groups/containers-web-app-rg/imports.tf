locals {
  imports        = var.import_existing ? toset(["this"]) : toset([])
  resource_group = "/subscriptions/${var.subscription_id}/resourceGroups/containers-web-app-rg"
}

import {
  for_each = local.imports
  to       = azurerm_resource_group.app
  id       = local.resource_group
}

import {
  for_each = local.imports
  to       = azurerm_linux_web_app.app
  id       = "${local.resource_group}/providers/Microsoft.Web/sites/rh-container-webapp"
}
