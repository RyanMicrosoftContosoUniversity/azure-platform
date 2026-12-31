resource "azurerm_resource_group" "app" {
  name     = "sql-mi-rg"
  location = "eastus2"
}

# Neither resource is attached to a subnet. The rules and routes are those SQL MI created.
locals {
  mi = "Microsoft.Sql-managedInstances_UseOnly_"

  # name = [priority, direction, access, protocol, source, destination, destination port, description]
  rules = {
    "${local.mi}mi-healthprobe-in-10-0-0-0-24-v11" = [100, "Inbound", "Allow", "*", "AzureLoadBalancer", "10.0.0.0/24", "*", "Allow Azure Load Balancer inbound traffic"]
    "${local.mi}mi-internal-in-10-0-0-0-24-v11"    = [101, "Inbound", "Allow", "*", "10.0.0.0/24", "10.0.0.0/24", "*", "Allow MI internal inbound traffic"]
    "allow_tds_inbound"                            = [1000, "Inbound", "Allow", "Tcp", "VirtualNetwork", "10.0.0.0/24", "1433", "Allow access to data via TDS"]
    "allow_redirect_inbound"                       = [1100, "Inbound", "Allow", "Tcp", "VirtualNetwork", "10.0.0.0/24", "11000-11999", "Allow inbound TDS redirect traffic to Managed Instance inside the virtual network"]
    "allow_geodr_inbound"                          = [1200, "Inbound", "Allow", "Tcp", "VirtualNetwork", "10.0.0.0/24", "5022", "Allow inbound GeoDR traffic inside the virtual network"]
    "public_endpoint_inbound"                      = [1300, "Inbound", "Allow", "Tcp", "Internet", "10.0.0.0/24", "3342", "Allow inbound traffic to Managed Instance through public endpoint"]
    "deny_all_inbound"                             = [4096, "Inbound", "Deny", "*", "*", "*", "*", "Deny all other inbound traffic"]
    "${local.mi}mi-optional-azure-out-10-0-0-0-24" = [100, "Outbound", "Allow", "Tcp", "10.0.0.0/24", "AzureCloud", "443", "Allow AzureCloud outbound https traffic"]
    "${local.mi}mi-aad-out-10-0-0-0-24-v11"        = [101, "Outbound", "Allow", "Tcp", "10.0.0.0/24", "AzureActiveDirectory", "443", "Allow communication with Azure Active Directory over https"]
    "${local.mi}mi-onedsc-out-10-0-0-0-24-v11"     = [102, "Outbound", "Allow", "Tcp", "10.0.0.0/24", "OneDsCollector", "443", "Allow communication with the One DS Collector over https"]
    "${local.mi}mi-internal-out-10-0-0-0-24-v11"   = [103, "Outbound", "Allow", "*", "10.0.0.0/24", "10.0.0.0/24", "*", "Allow MI internal outbound traffic"]
    "${local.mi}mi-strg-p-out-10-0-0-0-24-v11"     = [104, "Outbound", "Allow", "*", "10.0.0.0/24", "Storage.eastus2", "443", "Allow outbound communication with storage over HTTPS"]
    "${local.mi}mi-strg-s-out-10-0-0-0-24-v11"     = [105, "Outbound", "Allow", "*", "10.0.0.0/24", "Storage.centralus", "443", "Allow outbound communication with storage over HTTPS"]
    "allow_linkedserver_outbound"                  = [1000, "Outbound", "Allow", "Tcp", "10.0.0.0/24", "VirtualNetwork", "1433", "Allow outbound linked server traffic inside the virtual network"]
    "allow_redirect_outbound"                      = [1100, "Outbound", "Allow", "Tcp", "10.0.0.0/24", "VirtualNetwork", "11000-11999", "Allow outbound TDS redirect traffic from Managed Instance inside the virtual network"]
    "allow_geodr_outbound"                         = [1200, "Outbound", "Allow", "Tcp", "10.0.0.0/24", "VirtualNetwork", "5022", "Allow outbound GeoDR traffic inside the virtual network"]
    "allow_privatelink_outbound"                   = [1300, "Outbound", "Allow", "Tcp", "10.0.0.0/24", "VirtualNetwork", "443", "Allow outbound Private Link traffic inside the virtual network"]
    "allow_azurecloud_outbound"                    = [1400, "Outbound", "Allow", "Tcp", "VirtualNetwork", "AzureCloud", "443", "Allow outbound traffic to Azure Cloud, port 443"]
    "deny_all_outbound"                            = [4096, "Outbound", "Deny", "*", "*", "*", "*", "Deny all other outbound traffic"]
  }

  internet_routes = merge(
    { for index, prefix in [
      "65.55.188.0/24", "207.68.190.32/27", "13.106.78.32/27", "13.106.174.32/27", "13.106.4.96/27",
      "104.214.108.80/32", "52.179.184.76/32", "52.187.116.202/32", "52.177.202.6/32", "191.239.224.107/32",
      "40.79.84.180/32", "52.177.185.181/32", "52.167.104.0/32", "104.208.144.96/27", "52.167.106.96/27",
      "40.70.146.96/27", "52.173.243.204/32", "52.225.130.171/32", "191.236.199.225/32", "104.209.149.14/32",
    ] : "SqlManagement_${index}" => prefix },
    { for prefix in ["AzureActiveDirectory", "OneDsCollector", "Storage.centralus", "Storage.eastus2"] : "${local.mi}mi-${prefix}" => prefix },
    { for prefix in ["AzureCloud.centralus", "AzureCloud.eastus2"] : "${local.mi}optional-${prefix}" => prefix },
  )
}

resource "azurerm_network_security_group" "mi" {
  name                = "nsg-packtsqlmi"
  resource_group_name = azurerm_resource_group.app.name
  location            = azurerm_resource_group.app.location

  dynamic "security_rule" {
    for_each = local.rules
    content {
      name                       = security_rule.key
      priority                   = security_rule.value[0]
      direction                  = security_rule.value[1]
      access                     = security_rule.value[2]
      protocol                   = security_rule.value[3]
      source_address_prefix      = security_rule.value[4]
      source_port_range          = "*"
      destination_address_prefix = security_rule.value[5]
      destination_port_range     = security_rule.value[6]
      description                = security_rule.value[7]
    }
  }
}

resource "azurerm_route_table" "mi" {
  name                = "rt-packtsqlmi"
  resource_group_name = azurerm_resource_group.app.name
  location            = azurerm_resource_group.app.location

  route {
    name           = "${local.mi}subnet-10-0-0-0-24-to-vnetlocal"
    address_prefix = "10.0.0.0/24"
    next_hop_type  = "VnetLocal"
  }

  dynamic "route" {
    for_each = local.internet_routes
    content {
      name           = route.key
      address_prefix = route.value
      next_hop_type  = "Internet"
    }
  }
}
