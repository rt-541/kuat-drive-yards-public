output "vm_id" {
  description = "The ID of the created VM"
  value       = proxmox_vm_qemu.vm.vmid
}

output "vm_name" {
  description = "The name of the created VM"
  value       = proxmox_vm_qemu.vm.name
}

output "ip_address" {
  description = "The IP address of the VM"
  value       = var.ip_address
}

output "target_node" {
  description = "The Proxmox node hosting the VM"
  value       = proxmox_vm_qemu.vm.target_node
}

output "ssh_host" {
  description = "SSH connection string"
  value       = split("/", var.ip_address)[0]
}
