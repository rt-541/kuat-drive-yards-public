# Proxmox Connection Variables
variable "proxmox_api_url" {
  description = "Proxmox API endpoint (e.g., https://proxmox.example.com:8006/api2/json)"
  type        = string
}

variable "proxmox_api_token_id" {
  description = "Proxmox API token ID (format: user@realm!token_name)"
  type        = string
  sensitive   = true
}

variable "proxmox_api_token_secret" {
  description = "Proxmox API token secret"
  type        = string
  sensitive   = true
}

variable "proxmox_tls_insecure" {
  description = "Skip TLS verification (set to true for self-signed certificates)"
  type        = bool
  default     = false
}

# Default Proxmox Node
variable "default_proxmox_node" {
  description = "Default Proxmox node for VM/container creation"
  type        = string
  default     = "pve"
}

# Network Configuration
variable "network_gateway" {
  description = "Default network gateway"
  type        = string
  default     = "192.168.1.1"
}

variable "network_nameserver" {
  description = "Default DNS nameserver"
  type        = string
  default     = "8.8.8.8"
}

variable "network_bridge" {
  description = "Default network bridge"
  type        = string
  default     = "vmbr0"
}

# Storage Configuration
variable "default_storage" {
  description = "Default storage pool"
  type        = string
  default     = "local-lvm"
}

# SSH Configuration
variable "ssh_public_key" {
  description = "SSH public key for VM/container access"
  type        = string
}

# VM Template
variable "default_vm_template" {
  description = "Default cloud-init VM template name"
  type        = string
  default     = "ubuntu-cloud-template"
}

# LXC Template
variable "default_lxc_template" {
  description = "Default LXC OS template"
  type        = string
  default     = "local:vztmpl/ubuntu-22.04-standard_22.04-1_amd64.tar.zst"
}

# Kubernetes Configuration
variable "k8s_cluster_name" {
  description = "Name of the Kubernetes cluster"
  type        = string
  default     = "homelab"
}

variable "k8s_version" {
  description = "Kubernetes version"
  type        = string
  default     = "1.29.0"
}

variable "k8s_pod_network_cidr" {
  description = "Pod network CIDR for Kubernetes"
  type        = string
  default     = "10.244.0.0/16"
}

variable "k8s_service_network_cidr" {
  description = "Service network CIDR for Kubernetes"
  type        = string
  default     = "10.96.0.0/12"
}

# VM Sizing Presets
variable "vm_size_small" {
  description = "Small VM sizing preset"
  type = object({
    cores  = number
    memory = number
    disk   = string
  })
  default = {
    cores  = 1
    memory = 1024
    disk   = "20G"
  }
}

variable "vm_size_medium" {
  description = "Medium VM sizing preset"
  type = object({
    cores  = number
    memory = number
    disk   = string
  })
  default = {
    cores  = 2
    memory = 2048
    disk   = "30G"
  }
}

variable "vm_size_large" {
  description = "Large VM sizing preset"
  type = object({
    cores  = number
    memory = number
    disk   = string
  })
  default = {
    cores  = 4
    memory = 4096
    disk   = "50G"
  }
}

# Control plane LXC template (Debian 12)
variable "control_lxc_template" {
  description = "LXC OS template for the control-plane containers"
  type        = string
  default     = "local:vztmpl/debian-12-standard_12.12-1_amd64.tar.zst"
}
