resource "azurerm_resource_group" "app" {
  name     = "containers-web-app-rg"
  location = "eastus2"
}

resource "azurerm_linux_web_app" "app" {
  name                = "rh-container-webapp"
  resource_group_name = azurerm_resource_group.app.name
  location            = azurerm_resource_group.app.location

  # The plan lives in az-web-app-rg and is not managed or deleted by this stack.
  service_plan_id = "/subscriptions/${var.subscription_id}/resourceGroups/az-web-app-rg/providers/Microsoft.Web/serverFarms/ASP-azwebapprg-bda5"

  https_only                                     = true
  client_certificate_mode                        = "Required"
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false

  app_settings = {
    WEBSITES_ENABLE_APP_SERVICE_STORAGE = "false"
  }

  site_config {
    always_on         = false
    ftps_state        = "FtpsOnly"
    use_32_bit_worker = true

    application_stack {
      docker_image_name   = "k8se/quickstart:latest"
      docker_registry_url = "https://mcr.microsoft.com"
    }
  }

  # Azure holds this image's registry address in a form the provider cannot write back.
  # These settings apply on create and are left alone on an imported app.
  lifecycle {
    ignore_changes = [
      site_config[0].application_stack,
      site_config[0].ip_restriction_default_action,
      site_config[0].scm_ip_restriction_default_action,
    ]
  }
}
