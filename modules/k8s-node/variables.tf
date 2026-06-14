variable "vm_name" {
  description = "Name of the Kubernetes node VM"
  type        = string
}

variable "vm_id" {
  description = "Proxmox VM ID (must be unique)"
  type        = number
}

variable "target_node" {
  description = "Proxmox node where the VM will be created"
  type        = string
}

variable "node_type" {
  description = "Type of Kubernetes node (control-plane or worker)"
  type        = string
  validation {
    condition     = contains(["control-plane", "worker"], var.node_type)
    error_message = "node_type must be either 'control-plane' or 'worker'"
  }
}

variable "cluster_name" {
  description = "Name of the Kubernetes cluster"
  type        = string
}

variable "k8s_version" {
  description = "Kubernetes version to deploy (optional, for documentation)"
  type        = string
  default     = "latest"
}

variable "cores" {
  description = "Number of CPU cores (minimum 2 recommended for control-plane, 1 for worker)"
  type        = number
  default     = 2
}

variable "memory" {
  description = "Amount of RAM in MB (minimum 2048 for control-plane, 1024 for worker)"
  type        = number
  default     = 2048
}

variable "disk_size" {
  description = "Size of the primary disk"
  type        = string
  default     = "40G"
}

variable "storage" {
  description = "Storage pool for the VM disk"
  type        = string
  default     = "local-lvm"
}

variable "network_bridge" {
  description = "Network bridge to attach the VM to"
  type        = string
  default     = "vmbr0"
}

variable "ip_address" {
  description = "Static IP address with CIDR notation (e.g., '192.168.1.101/24')"
  type        = string
}

variable "gateway" {
  description = "Network gateway IP address"
  type        = string
}

variable "nameserver" {
  description = "DNS nameserver IP address"
  type        = string
  default     = "8.8.8.8"
}

variable "template_name" {
  description = "Name of the cloud-init template to clone from"
  type        = string
}

variable "ssh_keys" {
  description = "List of SSH public keys for authentication"
  type        = list(string)
  default     = []
}

variable "additional_tags" {
  description = "Additional tags beyond the default kubernetes tags"
  type        = list(string)
  default     = []
}

variable "pod_network_cidr" {
  description = "Pod network CIDR for Kubernetes (used for documentation)"
  type        = string
  default     = "10.244.0.0/16"
}

variable "service_network_cidr" {
  description = "Service network CIDR for Kubernetes (used for documentation)"
  type        = string
  default     = "10.96.0.0/12"
}

# ==============================================================================
# Ansible CIS Hardening Variables
# ==============================================================================

variable "enable_cis_hardening" {
  description = "Enable CIS hardening for Kubernetes nodes via Ansible"
  type        = bool
  default     = true
}

variable "cis_level" {
  description = "CIS hardening level (1 or 2)"
  type        = number
  default     = 1
  validation {
    condition     = var.cis_level == 1 || var.cis_level == 2
    error_message = "CIS level must be 1 or 2"
  }
}
