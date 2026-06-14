terraform {
  required_providers {
    proxmox = {
      source  = "telmate/proxmox"
      version = "~> 2.9.14"
    }
  }
}

resource "proxmox_vm_qemu" "vm" {
  name        = var.vm_name
  vmid        = var.vm_id
  target_node = var.target_node
  desc        = var.description != "" ? var.description : "Managed by Terraform - ${var.vm_name}"

  # Clone from template
  clone = var.template_name

  # VM resources
  cores   = var.cores
  sockets = 1
  memory  = var.memory

  # QEMU Guest Agent
  agent = var.agent_enabled ? 1 : 0

  # Boot settings
  onboot = var.start_on_boot

  # OS Type (Linux)
  os_type = "cloud-init"

  # Disk configuration
  disk {
    storage = var.storage
    size    = var.disk_size
    type    = "scsi"
    ssd     = 1
    iothread = 1
  }

  # Network configuration
  network {
    model  = "virtio"
    bridge = var.network_bridge
  }

  # Cloud-init configuration
  ipconfig0 = "ip=${var.ip_address},gw=${var.gateway}"

  nameserver = var.nameserver

  sshkeys = length(var.ssh_keys) > 0 ? join("\n", var.ssh_keys) : null

  # Lifecycle settings
  lifecycle {
    ignore_changes = [
      network,
      disk,
    ]
  }

  # Tags (if supported by provider version)
  tags = join(";", var.tags)
}

# ==============================================================================
# Ansible CIS Hardening Provisioner
# ==============================================================================

# Wait for cloud-init to complete before running Ansible
resource "null_resource" "wait_for_cloud_init" {
  count = var.enable_cis_hardening ? 1 : 0

  depends_on = [proxmox_vm_qemu.vm]

  provisioner "local-exec" {
    command = <<-EOT
      echo "Waiting for cloud-init to complete on ${var.vm_name}..."
      timeout 300 bash -c 'until ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null ${var.ansible_user}@${split("/", var.ip_address)[0]} "cloud-init status --wait" 2>/dev/null; do sleep 5; done' || echo "Timeout waiting for cloud-init, continuing anyway..."
    EOT
  }
}

# Run Ansible CIS hardening playbook
resource "null_resource" "ansible_hardening" {
  count = var.enable_cis_hardening ? 1 : 0

  depends_on = [null_resource.wait_for_cloud_init]

  triggers = {
    vm_id     = proxmox_vm_qemu.vm.id
    cis_level = var.cis_level
  }

  provisioner "local-exec" {
    command = <<-EOT
      echo "========================================="
      echo "Applying CIS Level ${var.cis_level} Hardening"
      echo "Target: ${var.vm_name} (${split("/", var.ip_address)[0]})"
      echo "========================================="

      cd ${path.root}/../../ansible && \
      ansible-playbook playbooks/linux_cis_hardening.yml \
        -i '${split("/", var.ip_address)[0]},' \
        -u ${var.ansible_user} \
        --extra-vars "target_host=${split("/", var.ip_address)[0]} cis_level=${var.cis_level} ansible_python_interpreter=${var.ansible_python_interpreter}" \
        -v
    EOT
  }
}
