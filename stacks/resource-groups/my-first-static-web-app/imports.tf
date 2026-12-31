locals {
  imports        = var.import_existing ? toset(["this"]) : toset([])
  resource_group = "/subscriptions/${var.subscription_id}/resourceGroups/my-first-static-web-app"
  static_web_app = "${local.resource_group}/providers/Microsoft.Web/staticSites/my-first-static-web-app"
}

import {
  for_each = local.imports
  to       = azurerm_resource_group.app
  id       = local.resource_group
}

import {
  for_each = local.imports
  to       = azurerm_static_web_app.app
  id       = local.static_web_app
}
