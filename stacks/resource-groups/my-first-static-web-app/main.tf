resource "azurerm_resource_group" "app" {
  name     = "my-first-static-web-app"
  location = "eastus2"
}

resource "azurerm_static_web_app" "app" {
  name                = "my-first-static-web-app"
  resource_group_name = azurerm_resource_group.app.name
  location            = azurerm_resource_group.app.location

  # The GitHub link needs a personal access token that Azure never returns. Content is
  # published by the source repository's workflow, so Terraform leaves the link alone.
  lifecycle {
    ignore_changes = [repository_url, repository_branch, repository_token]
  }
}
