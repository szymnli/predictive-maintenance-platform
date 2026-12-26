terraform {
  backend "azurerm" {
    resource_group_name  = "rg-pdm-tfstate"
    storage_account_name = "stpdmtf02e073"
    container_name       = "tfstate"
    key                  = "stage.tfstate"
    use_azuread_auth     = true
  }
}
