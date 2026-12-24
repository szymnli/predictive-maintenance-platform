resource "azurerm_resource_group" "dev" {
  name     = "rg-pdm-dev"
  location = var.location

  tags = {
    project     = "predictive-maintenance-platform"
    environment = "dev"
    managed_by  = "terraform"
  }
}
