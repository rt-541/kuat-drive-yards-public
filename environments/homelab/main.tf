# Proxmox Provider Configuration
provider "proxmox" {
  pm_api_url          = var.proxmox_api_url
  pm_api_token_id     = var.proxmox_api_token_id
  pm_api_token_secret = var.proxmox_api_token_secret
  pm_tls_insecure     = var.proxmox_tls_insecure
}

# ==============================================================================
# Kubernetes Cluster
# ==============================================================================

# Kubernetes Control Plane Nodes
module "k8s_control_plane" {
  source = "../../modules/k8s-node"
  count  = 3

  vm_name      = "k8s-cp-${count.index + 1}"
  vm_id        = 8001 + count.index
  target_node  = var.default_proxmox_node
  node_type    = "control-plane"
  cluster_name = var.k8s_cluster_name
  k8s_version  = var.k8s_version

  cores     = var.vm_size_medium.cores
  memory    = var.vm_size_medium.memory
  disk_size = var.vm_size_medium.disk
  storage   = var.default_storage

  network_bridge = var.network_bridge
  ip_address     = "192.168.1.${101 + count.index}/24"
  gateway        = var.network_gateway
  nameserver     = var.network_nameserver

  template_name = var.default_vm_template
  ssh_keys      = [var.ssh_public_key]

  pod_network_cidr     = var.k8s_pod_network_cidr
  service_network_cidr = var.k8s_service_network_cidr
}

# Kubernetes Worker Nodes
module "k8s_worker" {
  source = "../../modules/k8s-node"
  count  = 3

  vm_name      = "k8s-worker-${count.index + 1}"
  vm_id        = 8101 + count.index
  target_node  = var.default_proxmox_node
  node_type    = "worker"
  cluster_name = var.k8s_cluster_name
  k8s_version  = var.k8s_version

  cores     = var.vm_size_medium.cores
  memory    = var.vm_size_medium.memory
  disk_size = var.vm_size_medium.disk
  storage   = var.default_storage

  network_bridge = var.network_bridge
  ip_address     = "192.168.1.${111 + count.index}/24"
  gateway        = var.network_gateway
  nameserver     = var.network_nameserver

  template_name = var.default_vm_template
  ssh_keys      = [var.ssh_public_key]

  pod_network_cidr     = var.k8s_pod_network_cidr
  service_network_cidr = var.k8s_service_network_cidr
}

# ==============================================================================
# Service Containers (LXC)
# ==============================================================================

# Nginx Reverse Proxy
module "nginx_proxy" {
  source = "../../modules/lxc-container"

  hostname    = "nginx-proxy"
  vmid        = 9001
  target_node = var.default_proxmox_node

  cores       = 1
  memory      = 512
  rootfs_size = "8G"
  storage     = var.default_storage

  network_bridge = var.network_bridge
  ip_address     = "192.168.1.50/24"
  gateway        = var.network_gateway
  nameserver     = var.network_nameserver

  ostemplate   = var.default_lxc_template
  unprivileged = true
  ssh_keys     = [var.ssh_public_key]

  tags = ["web", "proxy", "nginx"]

  description = "Nginx reverse proxy for homelab services"
}

# ==============================================================================
# Management Node
# ==============================================================================

module "mgmt" {
  source = "../../modules/linux-vm"

  vm_name     = "mgmt"
  vm_id       = 9002
  target_node = "sienar"
  description = "Ansible/Terraform management control node"

  cores     = 2
  memory    = 2048
  disk_size = "20G"
  storage   = "local-lvm"

  network_bridge = var.network_bridge
  ip_address     = "192.168.1.10/24"
  gateway        = var.network_gateway
  nameserver     = var.network_nameserver

  template_name = "rhel9-cloud-template"
  ssh_keys      = [var.ssh_public_key]
  start_on_boot = true

  tags = ["mgmt", "ansible", "terraform"]

  enable_cis_hardening = true
  cis_level            = 2
}

# ==============================================================================
# Utility VMs (Examples - uncomment to use)
# ==============================================================================

# Example: Ubuntu Server VM
# module "ubuntu_server" {
#   source = "../../modules/linux-vm"
#
#   vm_name      = "ubuntu-server-01"
#   vm_id        = 7001
#   target_node  = var.default_proxmox_node
#
#   cores     = var.vm_size_small.cores
#   memory    = var.vm_size_small.memory
#   disk_size = var.vm_size_small.disk
#   storage   = var.default_storage
#
#   network_bridge = var.network_bridge
#   ip_address     = "192.168.1.200/24"
#   gateway        = var.network_gateway
#   nameserver     = var.network_nameserver
#
#   template_name = var.default_vm_template
#   ssh_keys      = [var.ssh_public_key]
#
#   tags = ["ubuntu", "server"]
#
#   description = "General purpose Ubuntu server"
# }

# Example: Additional LXC Container
# module "docker_host" {
#   source = "../../modules/lxc-container"
#
#   hostname    = "docker-host"
#   vmid        = 9002
#   target_node = var.default_proxmox_node
#
#   cores       = 2
#   memory      = 2048
#   rootfs_size = "20G"
#   storage     = var.default_storage
#
#   network_bridge = var.network_bridge
#   ip_address     = "192.168.1.51/24"
#   gateway        = var.network_gateway
#
#   ostemplate   = var.default_lxc_template
#   unprivileged = true
#   ssh_keys     = [var.ssh_public_key]
#
#   # Enable nesting for Docker
#   features = {
#     nesting = true
#     fuse    = true
#   }
#
#   tags = ["docker", "container-host"]
# }

# ==============================================================================
# Control Plane (primary + failover LXC)
# ==============================================================================

module "control_primary" {
  source = "../../modules/lxc-container"

  hostname    = "tarkin"
  vmid        = 9101
  target_node = "incomm"

  cores       = 1
  memory      = 1024
  swap        = 512
  rootfs_size = "12G"
  storage     = var.default_storage

  network_bridge = var.network_bridge
  ip_address     = "192.168.1.11/24"
  gateway        = var.network_gateway
  nameserver     = var.network_nameserver

  ostemplate   = var.control_lxc_template
  unprivileged = true
  ssh_keys     = [var.ssh_public_key]

  start_on_boot = true
  tags          = ["control-plane", "primary", "ansible", "opentofu"]
  description   = "Homelab control plane - PRIMARY (drives Ansible/OpenTofu)"
}

module "control_failover" {
  source = "../../modules/lxc-container"

  hostname    = "pellaeon"
  vmid        = 9102
  target_node = "sienar"

  cores       = 1
  memory      = 1024
  swap        = 512
  rootfs_size = "12G"
  storage     = var.default_storage

  network_bridge = var.network_bridge
  ip_address     = "192.168.1.12/24"
  gateway        = var.network_gateway
  nameserver     = var.network_nameserver

  ostemplate   = var.control_lxc_template
  unprivileged = true
  ssh_keys     = [var.ssh_public_key]

  start_on_boot = true
  tags          = ["control-plane", "failover", "ansible", "opentofu"]
  description   = "Homelab control plane - FAILOVER (warm standby)"
}

output "control_primary_ip" {
  description = "Primary control node SSH host"
  value       = module.control_primary.ssh_host
}

output "control_failover_ip" {
  description = "Failover control node SSH host"
  value       = module.control_failover.ssh_host
}

# ==============================================================================
# HA DNS (baremetal-pinned Pi-hole pair + keepalived VIP 192.168.1.2)
# ==============================================================================

module "dns_primary" {
  source = "../../modules/lxc-container"

  hostname    = "dns-incomm"
  vmid        = 9201
  target_node = "incomm"

  cores       = 1
  memory      = 1024
  swap        = 512
  rootfs_size = "8G"
  storage     = var.default_storage

  network_bridge = var.network_bridge
  ip_address     = "192.168.1.3/24"
  gateway        = var.network_gateway
  nameserver     = var.network_nameserver

  ostemplate   = var.control_lxc_template
  unprivileged = false # DHCP (raw/broadcast) + keepalived (VRRP) need privileged
  ssh_keys     = [var.ssh_public_key]

  start_on_boot = true
  tags          = ["dns", "pihole", "ha", "primary"]
  description   = "Baremetal-pinned Pi-hole - PRIMARY / keepalived MASTER (VIP 192.168.1.2)"
}

module "dns_secondary" {
  source = "../../modules/lxc-container"

  hostname    = "dns-sienar"
  vmid        = 9202
  target_node = "sienar"

  cores       = 1
  memory      = 1024
  swap        = 512
  rootfs_size = "8G"
  storage     = var.default_storage

  network_bridge = var.network_bridge
  ip_address     = "192.168.1.4/24"
  gateway        = var.network_gateway
  nameserver     = var.network_nameserver

  ostemplate   = var.control_lxc_template
  unprivileged = false
  ssh_keys     = [var.ssh_public_key]

  start_on_boot = true
  tags          = ["dns", "pihole", "ha", "secondary"]
  description   = "Baremetal-pinned Pi-hole - SECONDARY / keepalived BACKUP (VIP 192.168.1.2)"
}

output "dns_primary_ip" {
  description = "Primary Pi-hole LXC IP"
  value       = module.dns_primary.ssh_host
}

output "dns_secondary_ip" {
  description = "Secondary Pi-hole LXC IP"
  value       = module.dns_secondary.ssh_host
}

output "dns_vip" {
  description = "Keepalived DNS VIP"
  value       = "192.168.1.2"
}

# ==============================================================================
# HA Monitor (Uptime Kuma, baremetal-pinned LXC pair, keepalived VIP 192.168.1.14)
# ==============================================================================

module "monitor_primary" {
  source = "../../modules/lxc-container"

  hostname    = "kuma-sienar"
  vmid        = 9301
  target_node = "sienar"

  cores       = 1
  memory      = 1024
  swap        = 512
  rootfs_size = "8G"
  storage     = var.default_storage

  network_bridge = var.network_bridge
  ip_address     = "192.168.1.13/24"
  gateway        = var.network_gateway
  nameserver     = "192.168.1.2" # Pi-hole VIP: *.rt-541.io must resolve to LOCAL services

  ostemplate   = var.control_lxc_template
  unprivileged = false # keepalived VRRP needs privileged
  ssh_keys     = [var.ssh_public_key]

  start_on_boot = true
  tags          = ["monitor", "uptime-kuma", "ha", "primary"]
  description   = "Uptime Kuma - PRIMARY / keepalived MASTER (VIP 192.168.1.14)"
}

module "monitor_secondary" {
  source = "../../modules/lxc-container"

  hostname    = "kuma-incomm"
  vmid        = 9302
  target_node = "incomm"

  cores       = 1
  memory      = 1024
  swap        = 512
  rootfs_size = "8G"
  storage     = var.default_storage

  network_bridge = var.network_bridge
  ip_address     = "192.168.1.15/24"
  gateway        = var.network_gateway
  nameserver     = "192.168.1.2" # Pi-hole VIP: *.rt-541.io must resolve to LOCAL services

  ostemplate   = var.control_lxc_template
  unprivileged = false
  ssh_keys     = [var.ssh_public_key]

  start_on_boot = true
  tags          = ["monitor", "uptime-kuma", "ha", "secondary"]
  description   = "Uptime Kuma - SECONDARY / keepalived BACKUP (VIP 192.168.1.14)"
}

output "monitor_primary_ip" {
  value = module.monitor_primary.ssh_host
}
output "monitor_secondary_ip" {
  value = module.monitor_secondary.ssh_host
}

# ==============================================================================
# HA Observability (Prometheus + Grafana LXC pair, keepalived VIP 192.168.1.17)
# ==============================================================================

module "obs_primary" {
  source = "../../modules/lxc-container"

  hostname    = "obs-sienar"
  vmid        = 9401
  target_node = "sienar"

  cores       = 2
  memory      = 2048
  swap        = 512
  rootfs_size = "20G"
  storage     = var.default_storage

  network_bridge = var.network_bridge
  ip_address     = "192.168.1.16/24"
  gateway        = var.network_gateway
  nameserver     = "192.168.1.2"

  ostemplate   = var.control_lxc_template
  unprivileged = false # keepalived VRRP needs privileged
  ssh_keys     = [var.ssh_public_key]

  start_on_boot = true
  tags          = ["observability", "prometheus", "grafana", "ha", "primary"]
  description   = "Observability - PRIMARY / keepalived MASTER (VIP 192.168.1.17)"
}

module "obs_secondary" {
  source = "../../modules/lxc-container"

  hostname    = "obs-incomm"
  vmid        = 9402
  target_node = "incomm"

  cores       = 2
  memory      = 2048
  swap        = 512
  rootfs_size = "20G"
  storage     = var.default_storage

  network_bridge = var.network_bridge
  ip_address     = "192.168.1.18/24"
  gateway        = var.network_gateway
  nameserver     = "192.168.1.2"

  ostemplate   = var.control_lxc_template
  unprivileged = false
  ssh_keys     = [var.ssh_public_key]

  start_on_boot = true
  tags          = ["observability", "prometheus", "grafana", "ha", "secondary"]
  description   = "Observability - SECONDARY / keepalived BACKUP (VIP 192.168.1.17)"
}

output "obs_primary_ip" { value = module.obs_primary.ssh_host }
output "obs_secondary_ip" { value = module.obs_secondary.ssh_host }
