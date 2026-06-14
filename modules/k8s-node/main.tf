terraform {
  required_providers {
    proxmox = {
      source  = "telmate/proxmox"
      version = "~> 2.9.14"
    }
  }
}

# Use the linux-vm module as base
module "vm" {
  source = "../linux-vm"

  vm_name      = var.vm_name
  vm_id        = var.vm_id
  target_node  = var.target_node
  cores        = var.cores
  memory       = var.memory
  disk_size    = var.disk_size
  storage      = var.storage
  network_bridge = var.network_bridge
  ip_address   = var.ip_address
  gateway      = var.gateway
  nameserver   = var.nameserver
  template_name = var.template_name
  ssh_keys     = var.ssh_keys

  # K8s-specific description
  description = "Kubernetes ${var.node_type} node for cluster '${var.cluster_name}' - K8s version: ${var.k8s_version}"

  # Combine K8s tags with additional tags
  tags = concat(
    ["kubernetes", var.node_type, "cluster:${var.cluster_name}"],
    var.additional_tags
  )

  # K8s nodes should always start on boot
  start_on_boot = true

  # QEMU agent is essential for K8s nodes
  agent_enabled = true

  # Disable default Linux hardening - we'll use K8s-specific hardening
  enable_cis_hardening = false
}

# ==============================================================================
# Kubernetes-Specific CIS Hardening
# ==============================================================================

# Run Kubernetes-specific CIS hardening playbook
# This includes Linux CIS hardening plus K8s-specific configurations
resource "null_resource" "k8s_hardening" {
  count = var.enable_cis_hardening ? 1 : 0

  depends_on = [module.vm]

  triggers = {
    vm_id     = module.vm.vm_id
    cis_level = var.cis_level
    node_type = var.node_type
  }

  provisioner "local-exec" {
    command = <<-EOT
      echo "========================================="
      echo "Applying Kubernetes CIS Hardening"
      echo "Node Type: ${var.node_type}"
      echo "Target: ${var.vm_name} (${split("/", var.ip_address)[0]})"
      echo "========================================="

      # Wait a bit for VM to be fully ready
      sleep 10

      cd ${path.root}/../../ansible && \
      ansible-playbook playbooks/k8s_cis_hardening.yml \
        -i '${split("/", var.ip_address)[0]},' \
        -u lo204 \
        --extra-vars "target_host=${split("/", var.ip_address)[0]} node_type=${var.node_type} cis_level=${var.cis_level} ansible_python_interpreter=/usr/bin/python3" \
        -v
    EOT
  }
}
