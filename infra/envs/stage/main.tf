variable "admin_ip_cidr" {
  description = "Public IPv4 address allowed to SSH into the VM (x.x.x.x/32)"
  type        = string
}

module "environment" {
  source = "../../modules/environment"

  environment          = "stage"
  vnet_cidr            = "10.20.0.0/16"
  admin_ip_cidr        = var.admin_ip_cidr
  admin_ssh_public_key = file("${path.module}/../../ssh_keys/laptop.pub")
}

output "public_ip" {
  value = module.environment.public_ip
}
