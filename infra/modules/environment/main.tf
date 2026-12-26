locals {
  tags = {
    project     = "predictive-maintenance-platform"
    environment = var.environment
    managed_by  = "terraform"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "rg-pdm-${var.environment}"
  location = var.location
  tags     = local.tags
}
