mock_provider "azurerm" {}

override_resource {
  target = azurerm_resource_group.resource_group
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dashboards"
  }
}

variables {
  subscription_id         = "00000000-0000-0000-0000-000000000001"
  dashboard_template_path = "dashboard-input.json"
}

run "preview_create" {
  command = plan
}

run "create" {
  command = apply

  assert {
    condition     = jsondecode(azurerm_portal_dashboard.dashboard.dashboard_properties).mode == "first"
    error_message = "The dashboard input did not reach the resource body."
  }
  assert {
    condition     = jsondecode(azurerm_portal_dashboard.dashboard.dashboard_properties).reference == "/subscriptions/s/resourceGroups/external/providers/Microsoft.DataFactory/factories/example"
    error_message = "The external Data Factory reference was not preserved."
  }
}

run "changed" {
  command = plan
  variables {
    dashboard_template_path = "dashboard-changed.json"
  }
  assert {
    condition     = jsondecode(azurerm_portal_dashboard.dashboard.dashboard_properties).mode == "second"
    error_message = "The dashboard body change was not reflected in the plan."
  }
}
