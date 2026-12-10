# OpenStack  ================================================
variable "os_tenant_id" {
  description = "OpenStack tenant/project ID"
  type        = string
  sensitive   = true
}

variable "os_tenant_name" {
  description = "OpenStack tenant/project name"
  type        = string
  sensitive   = true
}

variable "os_username" {
  description = "OpenStack username"
  type        = string
  sensitive   = true
}

variable "os_password" {
  description = "OpenStack password"
  type        = string
  sensitive   = true
}

variable "os_region" {
  description = "OVH region (ex: RBX, GRA11)"
  type        = string
}

# VMs  ================================================
variable "ssh_public_key_path" {
  description = "Path to SSH public key"
  type        = string
}

variable "vm_image" {
  description = "OS image for VMs"
  type        = string
  default     = "Ubuntu 24.04"
}

variable "vm_flavor_k3s" {
  description = "Flavor for K3s server (default: d2-8)"
  type        = string
  default     = "d2-8"
}

variable "vm_flavor_runner" {
  description = "Flavor for runner-build (default: d2-4)"
  type        = string
  default     = "d2-4"
}
