variable "hostname" {
  description = "Hostname of the LXC container"
  type        = string
}

variable "vmid" {
  description = "Proxmox VMID for the container (must be unique)"
  type        = number
}

variable "target_node" {
  description = "Proxmox node where the container will be created"
  type        = string
}

variable "cores" {
  description = "Number of CPU cores"
  type        = number
  default     = 1
}

variable "memory" {
  description = "Amount of RAM in MB"
  type        = number
  default     = 512
}

variable "swap" {
  description = "Amount of SWAP in MB"
  type        = number
  default     = 512
}

variable "rootfs_size" {
  description = "Size of the root filesystem (e.g., '8G', '16G')"
  type        = string
  default     = "8G"
}

variable "storage" {
  description = "Storage pool for the container"
  type        = string
  default     = "local-lvm"
}

variable "network_bridge" {
  description = "Network bridge to attach the container to"
  type        = string
  default     = "vmbr0"
}

variable "ip_address" {
  description = "Static IP address with CIDR notation (e.g., '192.168.1.50/24')"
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

variable "ostemplate" {
  description = "LXC OS template (e.g., 'local:vztmpl/ubuntu-22.04-standard_22.04-1_amd64.tar.zst')"
  type        = string
}

variable "unprivileged" {
  description = "Create as unprivileged container"
  type        = bool
  default     = true
}

variable "ssh_keys" {
  description = "List of SSH public keys for authentication"
  type        = list(string)
  default     = []
}

variable "password" {
  description = "Root password for the container (optional, use ssh_keys instead)"
  type        = string
  default     = ""
  sensitive   = true
}

variable "tags" {
  description = "List of tags for organization and filtering"
  type        = list(string)
  default     = []
}

variable "start_on_boot" {
  description = "Whether to start the container automatically on boot"
  type        = bool
  default     = true
}

variable "description" {
  description = "Description of the container"
  type        = string
  default     = ""
}

variable "features" {
  description = "Container features (nesting, fuse, etc.)"
  type = object({
    nesting = optional(bool, false)
    fuse    = optional(bool, false)
    mount   = optional(string, "")
  })
  default = {
    nesting = false
    fuse    = false
    mount   = ""
  }
}
