# Kubernetes  ================================================
variable "kubeconfig_path" {
  description = "Path to kubeconfig file retrieved from K3s server"
  type        = string
  default     = "./kubeconfig.yaml"
}

variable "namespace" {
  description = "Kubernetes namespace for the project"
  type        = string
  default     = "flight-project"

  validation {
    condition     = can(regex("^[a-z0-9]([-a-z0-9]{0,61}[a-z0-9])?$", var.namespace))
    error_message = "namespace must be a DNS-1123 label: lowercase letters, digits and hyphens, 63 characters max."
  }
}

variable "namespace_monitoring" {
  description = "Kubernetes namespace for monitoring"
  type        = string
  default     = "monitoring"

  validation {
    condition     = can(regex("^[a-z0-9]([-a-z0-9]{0,61}[a-z0-9])?$", var.namespace_monitoring))
    error_message = "namespace_monitoring must be a DNS-1123 label: lowercase letters, digits and hyphens, 63 characters max."
  }
}

# Secrets  ================================================
variable "lufth_client_id" {
  description = "Lufthansa API client ID"
  type        = string
  sensitive   = true
}

variable "lufth_client_secret" {
  description = "Lufthansa API client secret"
  type        = string
  sensitive   = true
}

variable "lufth_grant_type" {
  description = "Lufthansa API grant type"
  type        = string
  sensitive   = true
}

variable "auth_api_key" {
  description = "API key for auth-api secret"
  type        = string
  sensitive   = true
}

variable "grafana_user" {
  description = "Grafana user"
  type        = string
  sensitive   = true
}

variable "grafana_pass" {
  description = "Grafana password"
  type        = string
  sensitive   = true
}

variable "gitlab_registry_user" {
  description = "GitLab registry username"
  type        = string
  sensitive   = true
}

variable "gitlab_registry_token" {
  description = "GitLab registry token"
  type        = string
  sensitive   = true
}
