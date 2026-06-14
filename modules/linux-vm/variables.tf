variable "vm_name" {
  description = "Name of the virtual machine"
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

variable "cores" {
  description = "Number of CPU cores"
  type        = number
  default     = 2
}

variable "memory" {
  description = "Amount of RAM in MB"
  type        = number
  default     = 2048
}

variable "disk_size" {
  description = "Size of the primary disk (e.g., '20G', '50G')"
  type        = string
  default     = "20G"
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
  description = "Static IP address with CIDR notation (e.g., '192.168.1.100/24')"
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

variable "tags" {
  description = "List of tags for organization and filtering"
  type        = list(string)
  default     = []
}

variable "start_on_boot" {
  description = "Whether to start the VM automatically on boot"
  type        = bool
  default     = true
}

variable "agent_enabled" {
  description = "Enable QEMU guest agent"
  type        = bool
  default     = true
}

variable "description" {
  description = "Description of the VM"
  type        = string
  default     = ""
}

# ==============================================================================
# Ansible CIS Hardening Variables
# ==============================================================================

variable "enable_cis_hardening" {
  description = "Enable CIS Level 1 hardening via Ansible after VM creation"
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

variable "ansible_user" {
  description = "SSH user for Ansible connection"
  type        = string
  default     = "lo204"  # Unified Star Wars droid management account
}

variable "ansible_python_interpreter" {
  description = "Python interpreter path for Ansible"
  type        = string
  default     = "/usr/bin/python3"
}
