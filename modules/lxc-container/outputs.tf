output "vmid" {
  description = "The VMID of the created container"
  value       = proxmox_lxc.container.vmid
}

output "hostname" {
  description = "The hostname of the created container"
  value       = proxmox_lxc.container.hostname
}

output "ip_address" {
  description = "The IP address of the container"
  value       = var.ip_address
}

output "target_node" {
  description = "The Proxmox node hosting the container"
  value       = proxmox_lxc.container.target_node
}

output "ssh_host" {
  description = "SSH connection string"
  value       = split("/", var.ip_address)[0]
}

output "unprivileged" {
  description = "Whether the container is unprivileged"
  value       = proxmox_lxc.container.unprivileged
}
