locals {
  imports = var.import_existing ? toset(["this"]) : toset([])
}

import {
  for_each = local.imports
  to       = azurerm_resource_group.resource_group
  id       = "/subscriptions/${var.subscription_id}/resourceGroups/dashboards"
}

import {
  for_each = local.imports
  to       = azurerm_portal_dashboard.dashboard
  id       = "/subscriptions/${var.subscription_id}/resourceGroups/dashboards/providers/Microsoft.Portal/dashboards/7618d74a-144e-4c58-a008-468223e78176"
}
