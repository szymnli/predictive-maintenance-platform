resource "azurerm_public_ip" "app" {
  name                = "pip-pdm-${local.environment}"
  location            = azurerm_resource_group.dev.location
  resource_group_name = azurerm_resource_group.dev.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_network_interface" "app" {
  name                = "nic-pdm-${local.environment}"
  location            = azurerm_resource_group.dev.location
  resource_group_name = azurerm_resource_group.dev.name
  tags                = local.tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.app.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.app.id
  }
}

resource "azurerm_linux_virtual_machine" "app" {
  name                  = "vm-pdm-${local.environment}"
  location              = azurerm_resource_group.dev.location
  resource_group_name   = azurerm_resource_group.dev.name
  size                  = var.vm_size
  admin_username        = "pdmadmin"
  network_interface_ids = [azurerm_network_interface.app.id]
  tags                  = local.tags

  disable_password_authentication = true

  admin_ssh_key {
    username   = "pdmadmin"
    public_key = file("${path.module}/ssh_keys/laptop.pub")
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
}

output "public_ip" {
  value = azurerm_public_ip.app.ip_address
}
