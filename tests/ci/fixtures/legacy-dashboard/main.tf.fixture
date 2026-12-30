# The group uses a direct AzAPI resource so Terraform can block accidental deletion.
resource "azapi_resource" "resource_group" {
  type      = "Microsoft.Resources/resourceGroups@2025-04-01"
  name      = "dashboards"
  parent_id = "/subscriptions/${var.subscription_id}"
  location  = "eastus2"
  body = {
    properties = {}
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "azapi_resource" "dashboard" {
  type      = "Microsoft.Portal/dashboards@2022-12-01-preview"
  name      = "7618d74a-144e-4c58-a008-468223e78176"
  location  = "eastus2"
  parent_id = azapi_resource.resource_group.id
  body = {
    properties = jsondecode(templatefile(var.dashboard_template_path, {}))
  }
  tags = {
    hidden-title = "ADF Dashboard - BicepADF"
  }

  # The published schema omits existing chart and clock tiles and rejects the GUID name.
  schema_validation_enabled = false

  lifecycle {
    # Import defaults this provider setting to true; it is not an Azure property.
    ignore_changes = [schema_validation_enabled]
  }
}
