variable "location" {
  description = "Azure region for all resources"
  type        = string
  default     = "austriaeast"
}

variable "admin_ip_cidr" {
  description = "Public IPv4 address allowed to SSH into the VMs, in CIDR notation (x.x.x.x/32)"
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_ip_cidr, 0)) && endswith(var.admin_ip_cidr, "/32")
    error_message = "admin_ip_cidr must be a single IPv4 address in CIDR notation, e.g. 203.0.113.10/32."
  }
}

variable "vm_size" {
  description = "Azure VM size"
  type        = string
  default     = "Standard_B2ats_v2"
}

variable "environment" {
  description = "Environment name, used in resource names and tags"
  type        = string

  validation {
    condition     = contains(["dev", "stage", "prod"], var.environment)
    error_message = "environment must be dev, stage or prod."
  }
}

variable "vnet_cidr" {
  description = "Address space of the virtual network, e.g. 10.10.0.0/16"
  type        = string
}

variable "admin_ssh_public_key" {
  description = "Public SSH key of the VM administrator"
  type        = string
}
