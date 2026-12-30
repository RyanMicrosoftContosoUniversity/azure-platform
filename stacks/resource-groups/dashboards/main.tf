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
  dashboard_properties = file(var.dashboard_template_path)
  tags = {
    hidden-title = "ADF Dashboard - BicepADF"
  }
}
