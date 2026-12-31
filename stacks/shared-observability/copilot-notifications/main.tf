locals {
  table_name  = "CopilotNotify_CL"
  stream_name = "Custom-${local.table_name}"

  event_columns = [
    { name = "EventTime", type = "datetime" },
    { name = "EventType", type = "string" },
    { name = "AgentStatus", type = "string" },
    { name = "Repository", type = "string" },
  ]

  messages = {
    attention = "Copilot requires your attention"
    completed = "Copilot has completed its work"
    error     = "Copilot encountered an unrecoverable error"
  }

  other_repositories = length(var.titled_repositories) == 0 ? "" : " | where Repository !in~ ('${join("', '", var.titled_repositories)}')"

  alerts = merge(
    { for kind, message in local.messages : kind => { kind = kind, name = message, filter = local.other_repositories } },
    { for pair in setproduct(var.titled_repositories, keys(local.messages)) : "${pair[0]}|${pair[1]}" => {
      kind   = pair[1]
      name   = "${pair[0]} - ${local.messages[pair[1]]}"
      filter = " | where Repository =~ '${pair[0]}'"
    } },
  )

  resource_group_id = var.create_resource_group ? azurerm_resource_group.this[0].id : data.azurerm_resource_group.this[0].id
  resource_group    = var.create_resource_group ? azurerm_resource_group.this[0].name : data.azurerm_resource_group.this[0].name

  workspace_id       = var.create_workspace ? azurerm_log_analytics_workspace.this[0].id : data.azurerm_log_analytics_workspace.this[0].id
  workspace_location = var.create_workspace ? azurerm_log_analytics_workspace.this[0].location : data.azurerm_log_analytics_workspace.this[0].location

  action_group_id = var.existing_action_group_id != null ? var.existing_action_group_id : azurerm_monitor_action_group.this[0].id
}

data "azuread_client_config" "current" {}

resource "azurerm_resource_group" "this" {
  count    = var.create_resource_group ? 1 : 0
  name     = var.resource_group_name
  location = var.location
}

data "azurerm_resource_group" "this" {
  count = var.create_resource_group ? 0 : 1
  name  = var.resource_group_name
}

resource "azurerm_log_analytics_workspace" "this" {
  count               = var.create_workspace ? 1 : 0
  name                = var.workspace_name
  resource_group_name = local.resource_group
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
}

data "azurerm_log_analytics_workspace" "this" {
  count               = var.create_workspace ? 0 : 1
  name                = var.workspace_name
  resource_group_name = var.workspace_resource_group_name
}

resource "azapi_resource" "table" {
  type      = "Microsoft.OperationalInsights/workspaces/tables@2022-10-01"
  name      = local.table_name
  parent_id = local.workspace_id

  body = {
    properties = {
      plan                 = "Analytics"
      retentionInDays      = 30
      totalRetentionInDays = 30
      schema = {
        name    = local.table_name
        columns = concat([{ name = "TimeGenerated", type = "datetime" }], local.event_columns)
      }
    }
  }
}

resource "azapi_resource" "data_collection_rule" {
  type      = "Microsoft.Insights/dataCollectionRules@2023-03-11"
  name      = var.data_collection_rule_name
  parent_id = local.resource_group_id
  location  = var.location

  body = {
    kind = "Direct"
    properties = {
      streamDeclarations = {
        (local.stream_name) = { columns = local.event_columns }
      }
      destinations = {
        logAnalytics = [{ name = "workspace", workspaceResourceId = local.workspace_id }]
      }
      dataFlows = [{
        streams      = [local.stream_name]
        destinations = ["workspace"]
        transformKql = "source | extend TimeGenerated = now()"
        outputStream = local.stream_name
      }]
    }
  }

  response_export_values = ["properties.immutableId", "properties.endpoints.logsIngestion"]
  depends_on             = [azapi_resource.table]

  lifecycle {
    precondition {
      condition     = lower(replace(local.workspace_location, " ", "")) == lower(var.location)
      error_message = "location must match the workspace region."
    }
  }
}

resource "azurerm_monitor_action_group" "this" {
  count               = var.existing_action_group_id == null ? 1 : 0
  name                = var.action_group_name
  resource_group_name = local.resource_group
  short_name          = var.action_group_short_name

  sms_receiver {
    name         = "primary"
    country_code = var.sms_country_code
    phone_number = var.sms_phone_number
  }
}

resource "azurerm_monitor_scheduled_query_rules_alert_v2" "this" {
  for_each = local.alerts

  name                = each.value.name
  display_name        = each.value.name
  resource_group_name = local.resource_group
  location            = var.location
  scopes              = [local.workspace_id]
  severity            = 3

  evaluation_frequency    = var.alert_evaluation_frequency
  window_duration         = var.alert_window_duration
  auto_mitigation_enabled = false

  criteria {
    query                   = "${local.table_name} | where ingestion_time() > ago(${lower(trimprefix(var.alert_evaluation_frequency, "PT"))}) | where EventType == '${each.value.kind}'${each.value.filter}"
    time_aggregation_method = "Count"
    operator                = "GreaterThan"
    threshold               = 0
  }

  action {
    action_groups = [local.action_group_id]
  }

  depends_on = [azapi_resource.table]
}

resource "azuread_application" "client" {
  display_name     = var.application_name
  sign_in_audience = "AzureADMyOrg"
  owners           = [data.azuread_client_config.current.object_id]
}

resource "azuread_application_certificate" "client" {
  application_id = azuread_application.client.id
  type           = "AsymmetricX509Cert"
  value          = file("${path.module}/${var.certificate_pem_path}")
}

resource "azuread_service_principal" "client" {
  client_id = azuread_application.client.client_id
  owners    = [data.azuread_client_config.current.object_id]
}

resource "azurerm_role_assignment" "publisher" {
  scope                = azapi_resource.data_collection_rule.id
  role_definition_name = "Monitoring Metrics Publisher"
  principal_id         = azuread_service_principal.client.object_id
  principal_type       = "ServicePrincipal"
}
