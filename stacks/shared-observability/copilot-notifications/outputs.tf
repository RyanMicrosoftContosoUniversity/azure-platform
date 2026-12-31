output "client_config" {
  description = "Read by the Copilot notification installer."
  value = {
    tenantId              = data.azuread_client_config.current.tenant_id
    clientId              = azuread_application.client.client_id
    logsIngestionEndpoint = azapi_resource.data_collection_rule.output.properties.endpoints.logsIngestion
    dcrImmutableId        = azapi_resource.data_collection_rule.output.properties.immutableId
    streamName            = local.stream_name
  }
}

output "titled_repositories" {
  value = var.titled_repositories
}

output "alert_rule_names" {
  value = [for rule in azurerm_monitor_scheduled_query_rules_alert_v2.this : rule.name]
}
