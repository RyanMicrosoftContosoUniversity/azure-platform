locals {
  imports        = var.import_existing ? toset(["this"]) : toset([])
  resource_group = "/subscriptions/${var.subscription_id}/resourceGroups/sql-mi-rg"
}

import {
  for_each = local.imports
  to       = azurerm_resource_group.app
  id       = local.resource_group
}

import {
  for_each = local.imports
  to       = azurerm_network_security_group.mi
  id       = "${local.resource_group}/providers/Microsoft.Network/networkSecurityGroups/nsg-packtsqlmi"
}

import {
  for_each = local.imports
  to       = azurerm_route_table.mi
  id       = "${local.resource_group}/providers/Microsoft.Network/routeTables/rt-packtsqlmi"
}
