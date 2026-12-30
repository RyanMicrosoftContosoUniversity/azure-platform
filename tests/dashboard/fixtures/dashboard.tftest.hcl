mock_provider "azurerm" {}

override_resource {
  target = azurerm_resource_group.resource_group
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dashboards"
  }
}

variables {
  subscription_id          = "00000000-0000-0000-0000-000000000001"
  data_factory_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/external/providers/Microsoft.DataFactory/factories/example"
}

run "preview_create" {
  command = plan
}

run "create" {
  command = apply

  assert {
    condition     = jsondecode(azurerm_portal_dashboard.dashboard.dashboard_properties).lenses["0"].parts["0"].metadata.settings.content.options.chart.metrics[0].resourceMetadata.id == var.data_factory_resource_id
    error_message = "The external Data Factory reference was not preserved."
  }
  assert {
    condition     = jsondecode(azurerm_portal_dashboard.dashboard.dashboard_properties).lenses["0"].parts["0"].metadata.settings.content.options.chart.metrics[0].metricVisualization.resourceDisplayName == "example"
    error_message = "The Data Factory display name was not preserved."
  }
  assert {
    condition     = alltrue([for i in range(5) : jsondecode(azurerm_portal_dashboard.dashboard.dashboard_properties).lenses["0"].parts[tostring(i)].metadata.settings.content.options.chart.metrics[0].resourceMetadata.id == var.data_factory_resource_id])
    error_message = "All five charts must reference the supplied Data Factory."
  }
}

run "changed" {
  command = plan
  variables {
    data_factory_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/external/providers/Microsoft.DataFactory/factories/other"
  }
  assert {
    condition     = jsondecode(azurerm_portal_dashboard.dashboard.dashboard_properties).lenses["0"].parts["0"].metadata.settings.content.options.chart.metrics[0].resourceMetadata.id == var.data_factory_resource_id
    error_message = "The changed Data Factory reference was not reflected in the plan."
  }
}
