# Ansible Configuration Management and Hardening

This directory contains Ansible playbooks, roles, and configurations for automated CIS Level 1 hardening of Linux systems and remote management of Windows 11 clients.

## Features

- **Automated CIS Level 1 Hardening** for Linux VMs (Ubuntu 20.04/22.04, RHEL 8/9)
- **Kubernetes-specific CIS hardening** with K8s requirements
- **Windows 11 remote management** via WinRM over HTTPS
- **Integrated with Terraform** for automatic hardening after VM provisioning
- **Idempotent playbooks** - safe to run multiple times
- **Comprehensive group_vars** for customization

## Directory Structure

```
ansible/
├── ansible.cfg                 # Ansible configuration
├── requirements.yml            # Ansible Galaxy dependencies
├── inventory/
│   ├── terraform.py           # Dynamic inventory from Terraform state
│   └── windows_clients.yml    # Static Windows 11 client inventory
├── playbooks/
│   ├── linux_cis_hardening.yml       # Linux CIS Level 1 hardening
│   ├── k8s_cis_hardening.yml        # Kubernetes node hardening
│   └── windows_management.yml        # Windows 11 management
├── group_vars/
│   ├── linux.yml              # Linux hardening configuration
│   ├── k8s.yml                # Kubernetes-specific settings
│   └── windows.yml            # Windows management settings
└── roles/                      # Custom roles (optional)
```

## Prerequisites

### Required Software

```bash
# Python 3.8+
python3 --version

# Ansible 2.14+
pip3 install ansible

# Ansible collections and roles
ansible-galaxy install -r requirements.yml

# For Windows management
pip3 install pywinrm[kerberos] requests-credssp
```

### Linux VM Requirements

- Ubuntu 20.04/22.04, RHEL 8/9, or compatible Linux distribution
- SSH access with sudo privileges
- Python 3 installed
- Cloud-init completed (automatically handled by Terraform)
- **LO-204 management account** configured (see [Account Management](#lo-204-unified-management-account))

### Windows 11 Requirements

- Windows 11 Pro or Enterprise
- WinRM over HTTPS configured (see [Windows Setup](#windows-11-setup))
- PowerShell 5.1+
- Administrator credentials

## Quick Start

### 1. Install Ansible Dependencies

```bash
cd ansible

# Install Ansible Galaxy roles and collections
ansible-galaxy install -r requirements.yml

# Verify installation
ansible --version
```

### 2. Test Connectivity

```bash
# Test Linux VMs (after Terraform creates them)
ansible -i inventory/terraform.py all -m ping

# Test Windows clients
ansible -i inventory/windows_clients.yml windows_clients -m win_ping
```

### 3. Run Hardening (Manual)

```bash
# Linux CIS hardening
ansible-playbook playbooks/linux_cis_hardening.yml

# Kubernetes node hardening
ansible-playbook playbooks/k8s_cis_hardening.yml --extra-vars "node_type=control-plane"

# Windows management
ansible-playbook -i inventory/windows_clients.yml playbooks/windows_management.yml
```

## LO-204 Unified Management Account

All Ansible playbooks use **LO-204**, a unified Star Wars themed droid management account, for consistent access across all Linux systems.

### Quick Overview

- **Username**: `lo204`
- **Authentication**: SSH keys only (password disabled)
- **Privileges**: Full passwordless sudo
- **Configured in**: [ansible.cfg](ansible.cfg) as `remote_user = lo204`

### Setting Up LO-204

#### For New VMs (Automatic)

New VMs created via Terraform automatically get the lo204 account through cloud-init:

```yaml
# templates/cloud-init/user-data-lo204.yml creates the account
users:
  - name: lo204
    sudo: ALL=(ALL) NOPASSWD:ALL
    ssh_authorized_keys: [...]
```

#### For Existing Systems (Manual)

Run the account creation playbook on existing systems:

```bash
# Create lo204 on all hosts
ansible-playbook playbooks/create_lo204_account.yml -i inventory/ -u ubuntu

# For RHEL/Rocky/Alma systems
ansible-playbook playbooks/create_lo204_account.yml -i inventory/ -u cloud-user

# Customize SSH keys in the playbook before running!
```

Edit [playbooks/create_lo204_account.yml](playbooks/create_lo204_account.yml) and add your SSH keys:

```yaml
vars:
  lo204_ssh_keys:
    - "ssh-rsa AAAAB3NzaC1yc2EA... your-key-here"
    - "ssh-ed25519 AAAAC3NzaC1lZDI1... your-other-key"
```

### Using LO-204

```bash
# SSH access
ssh lo204@192.168.1.100

# Run Ansible (uses lo204 by default)
ansible all -m ping

# Override if needed
ansible all -m ping -u ubuntu
```

### Why LO-204?

- **Consistency**: Same account across Ubuntu, RHEL, Rocky, Alma, Debian
- **Security**: SSH keys only, no passwords
- **Automation**: Simplified Ansible configurations
- **Auditing**: Centralized account for all infrastructure changes

## Linux CIS Hardening

### Automatic Hardening via Terraform

By default, CIS Level 1 hardening is **automatically applied** when Terraform creates Linux VMs:

```hcl
module "web_server" {
  source = "../../modules/linux-vm"

  # ... VM configuration ...

  # CIS hardening (enabled by default)
  enable_cis_hardening = true  # Optional: defaults to true
  cis_level            = 1     # Optional: 1 or 2, defaults to 1
}
```

### Manual Hardening

To manually run hardening on existing VMs:

```bash
# Single host
ansible-playbook playbooks/linux_cis_hardening.yml \
  -i '192.168.1.100,' \
  -u lo204 \
  --extra-vars "cis_level=1"

# Multiple hosts via inventory
ansible-playbook playbooks/linux_cis_hardening.yml \
  -i inventory/terraform.py \
  --limit "tag_web"
```

### CIS Controls Applied

The playbook applies **CIS Benchmark Level 1** controls including:

- **Filesystem hardening**: Disabled unnecessary filesystems, configured mount options
- **Software updates**: Ensured system is up to date
- **Filesystem integrity**: Installed and configured AIDE
- **Secure boot**: Configured GRUB bootloader
- **Process hardening**: Configured core dumps, address space randomization
- **Mandatory access control**: AppArmor/SELinux configuration
- **Warning banners**: Configured login banners
- **Time synchronization**: systemd-timesyncd or chrony
- **System accounting**: auditd configured and enabled
- **Logging**: rsyslog/syslog-ng configured
- **Access control**: PAM configuration, password policies
- **User accounts**: Root account secured, user account policies
- **SSH hardening**: Strong ciphers, key-based auth only, root login disabled
- **Firewall**: UFW/firewalld configured with deny-all default
- **File permissions**: System file permissions audited and corrected

### Customizing Hardening

Edit [group_vars/linux.yml](group_vars/linux.yml) to customize hardening:

```yaml
# Example: Disable specific CIS rules
ubuntu22cis_rule_1_5_3: false  # Don't require interactive boot

# Example: Keep specific services enabled
ubuntu22cis_required_services:
  - sshd
  - qemu-guest-agent
  - custom-service
```

## Kubernetes Node Hardening

### Automatic Hardening

K8s nodes are automatically hardened when created via Terraform:

```hcl
module "k8s_control_plane" {
  source = "../../modules/k8s-node"

  node_type    = "control-plane"
  cluster_name = "homelab"

  # K8s-specific hardening (enabled by default)
  enable_cis_hardening = true
}
```

### K8s-Specific Configurations

The K8s hardening playbook includes:

- **All Linux CIS controls** (with K8s-compatible overrides)
- **Kernel modules**: overlay, br_netfilter
- **Sysctl parameters**: IP forwarding, bridge netfilter
- **Swap disabled**: Required for Kubernetes
- **Container runtime**: containerd with SystemdCgroup
- **Firewall rules**: K8s API, etcd, kubelet ports
- **Audit rules**: K8s config files, binaries
- **Kubelet hardening**: Anonymous auth disabled, webhook authorization

### Node-Type Specific Hardening

```bash
# Control plane nodes
ansible-playbook playbooks/k8s_cis_hardening.yml \
  --extra-vars "node_type=control-plane"

# Worker nodes
ansible-playbook playbooks/k8s_cis_hardening.yml \
  --extra-vars "node_type=worker"
```

## Windows 11 Management

### Windows 11 Setup

Run this PowerShell script **on each Windows client** as Administrator:

```powershell
# On Windows 11 client
cd scripts
.\setup_windows_winrm.ps1
```

This configures:
- WinRM over HTTPS (port 5986)
- Self-signed certificate
- Firewall rules
- Trusted hosts

### Inventory Configuration

Edit [inventory/windows_clients.yml](inventory/windows_clients.yml):

```yaml
windows_clients:
  hosts:
    win11-client-01:
      ansible_host: 192.168.1.150
    win11-client-02:
      ansible_host: 192.168.1.151
  vars:
    ansible_user: Administrator
    ansible_password: "{{ vault_windows_password }}"  # Use Ansible Vault!
```

### Test Connectivity

```bash
ansible -i inventory/windows_clients.yml windows_clients -m win_ping
```

### Run Windows Management

```bash
ansible-playbook -i inventory/windows_clients.yml playbooks/windows_management.yml
```

### Windows Management Features

The Windows playbook can:

- **Install Windows Updates** (CriticalUpdates, SecurityUpdates)
- **Install software** via Chocolatey
- **Configure Windows Firewall**
- **Configure Windows Defender**
- **Apply security policies** (disable SMBv1, set password policies)
- **Configure Remote Desktop**
- **Manage services** (enable/disable)
- **Configure event logs**
- **Time synchronization**

### Customizing Windows Management

Edit [group_vars/windows.yml](group_vars/windows.yml):

```yaml
# Enable/disable features
apply_windows_updates: true
install_chocolatey_packages: true
configure_firewall: true

# Add software packages
chocolatey:
  packages:
    - googlechrome
    - your-custom-package
```

## Verification

### Verify Linux Hardening

```bash
# SSH into the VM
ssh ubuntu@192.168.1.100

# Check auditd
sudo systemctl status auditd

# Check firewall
sudo ufw status

# Check SSH config
sudo sshd -T | grep -i permitrootlogin

# View hardening marker
cat /etc/cis-hardening-applied
```

### Verify K8s Hardening

```bash
# Check kernel modules
lsmod | grep -E 'overlay|br_netfilter'

# Check sysctl
sysctl net.bridge.bridge-nf-call-iptables

# Check swap
free -h  # Should show 0 swap

# Check containerd
sudo systemctl status containerd

# View K8s hardening marker
cat /etc/k8s-cis-hardening-applied
```

### Verify Windows Configuration

```powershell
# On Windows client
Test-WSMan -ComputerName localhost -UseSSL

# Check Windows Defender
Get-MpComputerStatus

# Check firewall
Get-NetFirewallProfile
```

## Troubleshooting

### Linux/K8s Issues

**Problem**: SSH connection fails during Ansible run

```bash
# Solution: Ensure cloud-init completed
ssh ubuntu@192.168.1.100 "cloud-init status --wait"

# Check SSH key
ssh -i ~/.ssh/id_rsa ubuntu@192.168.1.100
```

**Problem**: Ansible role not found

```bash
# Solution: Install requirements
cd ansible
ansible-galaxy install -r requirements.yml --force
```

**Problem**: Python not found

```bash
# Solution: Specify python interpreter
ansible-playbook playbooks/linux_cis_hardening.yml \
  --extra-vars "ansible_python_interpreter=/usr/bin/python3"
```

**Problem**: K8s node won't join cluster after hardening

```bash
# Solution: Check firewall rules
sudo ufw status
sudo ufw allow 6443/tcp  # API server
sudo ufw allow 10250/tcp  # Kubelet
```

### Windows Issues

**Problem**: WinRM connection refused

```powershell
# On Windows client
Test-WSMan -ComputerName localhost -UseSSL

# Restart WinRM
Restart-Service WinRM

# Check listener
winrm enumerate winrm/config/listener
```

**Problem**: Authentication failed

```bash
# Solution: Verify credentials
ansible windows_clients -i inventory/windows_clients.yml -m win_ping -vvv

# Use Ansible Vault for passwords
ansible-vault create group_vars/windows/vault.yml
```

**Problem**: Certificate validation error

```yaml
# Solution: Disable cert validation (testing only)
ansible_winrm_server_cert_validation: ignore
```

## Security Best Practices

### For Linux

1. **Use SSH keys** instead of passwords
2. **Limit sudo access** to specific users
3. **Review CIS controls** before applying Level 2
4. **Test in non-production** first
5. **Keep Ansible roles updated**

### For Windows

1. **Use Ansible Vault** for credentials:
   ```bash
   ansible-vault create group_vars/windows/vault.yml
   ansible-playbook --ask-vault-pass ...
   ```

2. **Replace self-signed certificates** with CA-signed certs
3. **Limit TrustedHosts** to specific IPs (not `*`)
4. **Use least-privilege accounts** (not Administrator)
5. **Enable Windows Firewall** with strict rules

## Advanced Usage

### Dynamic Inventory

Use Terraform state as Ansible inventory:

```bash
# Generate inventory from Terraform
cd ansible/inventory
chmod +x terraform.py
./terraform.py --list

# Use with playbooks
ansible-playbook -i inventory/terraform.py playbooks/linux_cis_hardening.yml
```

### Ansible Vault

Encrypt sensitive data:

```bash
# Create vault file
ansible-vault create group_vars/windows/vault.yml

# Edit vault
ansible-vault edit group_vars/windows/vault.yml

# Run playbook with vault
ansible-playbook playbooks/windows_management.yml --ask-vault-pass
```

### Tags

Run specific sections:

```bash
# Only configure firewall
ansible-playbook playbooks/linux_cis_hardening.yml --tags firewall

# Skip certain tasks
ansible-playbook playbooks/linux_cis_hardening.yml --skip-tags auditd
```

## References

- [CIS Benchmarks](https://www.cisecurity.org/cis-benchmarks/)
- [Ansible Lockdown](https://github.com/ansible-lockdown)
- [Ansible Windows Modules](https://docs.ansible.com/ansible/latest/collections/ansible/windows/)
- [WinRM Setup](https://docs.ansible.com/ansible/latest/user_guide/windows_setup.html)

## Support

For issues:
1. Check the [troubleshooting section](#troubleshooting)
2. Review Ansible verbose output with `-vvv`
3. Check `/var/log/ansible.log` on control node
4. Review system logs: `journalctl -xe`

---

**Last Updated**: 2026-02-12
