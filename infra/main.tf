locals {
  environment = "dev"

  tags = {
    project     = "predictive-maintenance-platform"
    environment = local.environment
    managed_by  = "terraform"
  }
}

resource "azurerm_resource_group" "dev" {
  name     = "rg-pdm-${local.environment}"
  location = var.location
  tags     = local.tags
}
