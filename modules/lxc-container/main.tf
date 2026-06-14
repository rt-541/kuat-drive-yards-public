terraform {
  required_providers {
    proxmox = {
      source  = "telmate/proxmox"
      version = "~> 2.9.14"
    }
  }
}

resource "proxmox_lxc" "container" {
  hostname    = var.hostname
  vmid        = var.vmid
  target_node = var.target_node
  description = var.description != "" ? var.description : "Managed by Terraform - ${var.hostname}"

  # OS Template
  ostemplate = var.ostemplate

  # Container resources
  cores  = var.cores
  memory = var.memory
  swap   = var.swap

  # Unprivileged container
  unprivileged = var.unprivileged

  # Boot settings
  onboot = var.start_on_boot
  start  = true

  # Root filesystem
  rootfs {
    storage = var.storage
    size    = var.rootfs_size
  }

  # Network configuration
  network {
    name   = "eth0"
    bridge = var.network_bridge
    ip     = var.ip_address
    gw     = var.gateway
  }

  # DNS configuration
  nameserver = var.nameserver

  # SSH keys
  ssh_public_keys = length(var.ssh_keys) > 0 ? join("\n", var.ssh_keys) : null

  # Password (if provided)
  password = var.password != "" ? var.password : null

  # Container features
  features {
    nesting = var.features.nesting
    fuse    = var.features.fuse
    mount   = var.features.mount != "" ? var.features.mount : null
  }

  # Tags
  tags = join(";", var.tags)
}
