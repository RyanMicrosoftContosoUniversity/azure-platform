locals {
  data_factory_id_json   = trimsuffix(trimprefix(jsonencode(var.data_factory_resource_id), "\""), "\"")
  data_factory_name_json = trimsuffix(trimprefix(jsonencode(basename(var.data_factory_resource_id)), "\""), "\"")
}

resource "azurerm_resource_group" "resource_group" {
  name     = "dashboards"
  location = "eastus2"

  lifecycle {
    prevent_destroy = true
  }
}

resource "azurerm_portal_dashboard" "dashboard" {
  name                 = "7618d74a-144e-4c58-a008-468223e78176"
  resource_group_name  = azurerm_resource_group.resource_group.name
  location             = "eastus2"
  dashboard_properties = replace(replace(file("${path.module}/dashboard-properties.json"), "__DATA_FACTORY_RESOURCE_ID__", local.data_factory_id_json), "__DATA_FACTORY_NAME__", local.data_factory_name_json)
  tags = {
    hidden-title = "ADF Dashboard - ${basename(var.data_factory_resource_id)}"
  }
}
