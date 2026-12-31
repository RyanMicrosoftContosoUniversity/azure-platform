resource "azurerm_resource_group" "app" {
  name     = "rag-workshop-rg"
  location = "eastus"
  tags = {
    "workshop" = "RAG"
  }
}
