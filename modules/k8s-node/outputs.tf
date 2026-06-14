output "vm_id" {
  description = "The ID of the created Kubernetes node VM"
  value       = module.vm.vm_id
}

output "vm_name" {
  description = "The name of the created Kubernetes node VM"
  value       = module.vm.vm_name
}

output "ip_address" {
  description = "The IP address of the Kubernetes node"
  value       = module.vm.ip_address
}

output "ssh_host" {
  description = "SSH connection string"
  value       = module.vm.ssh_host
}

output "target_node" {
  description = "The Proxmox node hosting the VM"
  value       = module.vm.target_node
}

output "node_type" {
  description = "The type of Kubernetes node (control-plane or worker)"
  value       = var.node_type
}

output "cluster_name" {
  description = "The name of the Kubernetes cluster"
  value       = var.cluster_name
}

output "k8s_version" {
  description = "The Kubernetes version"
  value       = var.k8s_version
}
