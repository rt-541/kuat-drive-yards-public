# Red Hat Enterprise Linux Setup Guide

This guide covers RHEL-specific setup and configuration for the Proxmox infrastructure.

## RHEL-Specific Features

### ✅ Fully Supported
- **RHEL 8** - CIS Level 1 & 2 hardening
- **RHEL 9** - CIS Level 1 & 2 hardening
- **Rocky Linux** / **AlmaLinux** - Community RHEL rebuilds
- **CentOS Stream** - Rolling preview of RHEL

### Key Differences from Ubuntu

| Feature | RHEL | Ubuntu |
|---------|------|--------|
| Package Manager | `dnf` / `yum` | `apt` |
| Firewall | `firewalld` | `ufw` |
| MAC System | SELinux | AppArmor |
| Time Sync | `chronyd` | `systemd-timesyncd` |
| Audit Package | `audit` | `auditd` |
| Init System | systemd | systemd |

## Prerequisites

### 1. RHEL Subscription

For official RHEL, you need a valid subscription:

```bash
# Register system
sudo subscription-manager register --username your-username

# Auto-attach subscription
sudo subscription-manager attach --auto

# Or use specific pool
sudo subscription-manager attach --pool=your-pool-id

# Enable required repos
sudo subscription-manager repos --enable codeready-builder-for-rhel-9-x86_64-rpms
```

**Alternative:** Use Rocky Linux or AlmaLinux (no subscription needed)

### 2. Cloud-Init Template for RHEL

Create a cloud-init VM template in Proxmox:

```bash
# Download RHEL 9 cloud image (requires Red Hat account)
# Or download Rocky Linux 9
wget https://download.rockylinux.org/pub/rocky/9/images/x86_64/Rocky-9-GenericCloud-Base.latest.x86_64.qcow2

# Create VM
qm create 9001 \
  --name rhel9-cloud-template \
  --memory 2048 \
  --cores 2 \
  --net0 virtio,bridge=vmbr0

# Import disk
qm importdisk 9001 Rocky-9-GenericCloud-Base.latest.x86_64.qcow2 local-lvm

# Attach disk
qm set 9001 --scsihw virtio-scsi-pci --scsi0 local-lvm:vm-9001-disk-0

# Add cloud-init drive
qm set 9001 --ide2 local-lvm:cloudinit

# Set boot disk
qm set 9001 --boot c --bootdisk scsi0

# Add serial console
qm set 9001 --serial0 socket --vga serial0

# Enable QEMU guest agent
qm set 9001 --agent enabled=1

# Convert to template
qm template 9001
```

## Configuration

### 1. RHEL-Specific Group Variables

The repository includes [group_vars/rhel.yml](group_vars/rhel.yml) with RHEL-optimized settings:

```yaml
# Key configurations
rhel9cis_firewall: firewalld              # Use firewalld
rhel9cis_selinux_state: enforcing         # SELinux enforcing mode
rhel9cis_time_sync: chrony                # Use chronyd for NTP
rhel9cis_use_dnf: true                    # Use dnf package manager
```

### 2. SELinux Configuration

SELinux is enabled by default in enforcing mode:

```bash
# Check SELinux status
sestatus

# View SELinux denials
ausearch -m avc -ts recent

# Allow specific context (if needed)
semanage fcontext -a -t httpd_sys_content_t "/web(/.*)?"
restorecon -Rv /web
```

### 3. Firewalld Configuration

Firewalld zones and services:

```bash
# Check firewall status
firewall-cmd --state
firewall-cmd --list-all

# Allow service
firewall-cmd --permanent --add-service=http
firewall-cmd --reload

# Allow port
firewall-cmd --permanent --add-port=8080/tcp
firewall-cmd --reload

# List zones
firewall-cmd --get-zones
```

## Terraform Configuration

### Create RHEL VM

```hcl
module "rhel_server" {
  source = "../../modules/linux-vm"

  vm_name      = "rhel9-server-01"
  vm_id        = 7001
  target_node  = "pve"

  cores     = 2
  memory    = 4096
  disk_size = "40G"
  storage   = "local-lvm"

  network_bridge = "vmbr0"
  ip_address     = "192.168.1.200/24"
  gateway        = "192.168.1.1"

  template_name = "rhel9-cloud-template"  # Use RHEL template
  ssh_keys      = [var.ssh_public_key]

  # CIS hardening (automatic)
  enable_cis_hardening = true
  cis_level            = 1

  # Use unified LO-204 management account
  ansible_user = "lo204"  # Unified Star Wars droid management account

  tags = ["rhel", "server"]
}
```

**Important:** Use the unified `lo204` management account across all systems (Ubuntu, RHEL, Rocky, Alma). Configure your cloud-init templates to create this account.

## Ansible Usage

### Manual Hardening

```bash
# Run CIS hardening on RHEL systems
ansible-playbook playbooks/linux_cis_hardening.yml \
  -i '192.168.1.200,' \
  -u lo204 \
  --extra-vars "cis_level=1"

# The playbook automatically detects RHEL and applies appropriate hardening
```

### Verify CIS Compliance

```bash
# SSH into RHEL system
ssh lo204@192.168.1.200

# Check hardening was applied
cat /etc/cis-hardening-applied

# Verify auditd
sudo systemctl status auditd

# Check firewall
sudo firewall-cmd --list-all

# Check SELinux
sestatus

# Verify SSH hardening
sudo sshd -T | grep -E 'permitroot|permitempty'
```

## RHEL-Specific CIS Controls

### Critical Controls Applied

1. **SELinux** - Enforcing mode with targeted policy
2. **Firewalld** - Default deny, SSH allowed
3. **Audit** - auditd configured with comprehensive rules
4. **SSH** - Root login disabled, strong ciphers only
5. **Chronyd** - NTP time synchronization
6. **AIDE** - File integrity monitoring
7. **Password policies** - pwquality enforced (14+ chars, complexity)
8. **Account lockout** - faillock configured (5 attempts)
9. **Kernel hardening** - sysctl parameters optimized
10. **Service hardening** - Unnecessary services disabled

### Firewall Rules

Default configuration allows:
- **SSH** (port 22)
- **DHCPv6** client
- **QEMU guest agent**

Add custom rules in `group_vars/rhel.yml`:

```yaml
rhel9cis_firewall_allowed_services:
  - ssh
  - http
  - https
  - dhcpv6-client
```

## Package Management for RHEL

### Using dnf/yum

```bash
# Install packages
sudo dnf install -y package-name

# Update system
sudo dnf update -y

# List installed packages
sudo dnf list installed

# Search for package
sudo dnf search keyword

# Enable additional repos
sudo dnf install epel-release  # EPEL repository
```

### EPEL Repository

Extra Packages for Enterprise Linux (EPEL):

```bash
# RHEL 9
sudo dnf install -y https://dl.fedoraproject.org/pub/epel/epel-release-latest-9.noarch.rpm

# RHEL 8
sudo dnf install -y https://dl.fedoraproject.org/pub/epel/epel-release-latest-8.noarch.rpm
```

## Troubleshooting

### SELinux Denials

```bash
# View recent denials
ausearch -m avc -ts recent

# Generate policy from denials
ausearch -m avc -ts recent | audit2allow -M mypolicy
semodule -i mypolicy.pp

# Temporarily set to permissive (for testing only!)
sudo setenforce 0  # Don't do this in production!
sudo setenforce 1  # Re-enable
```

### Firewalld Issues

```bash
# Check if firewalld is blocking
sudo firewall-cmd --list-all

# Check logs
sudo journalctl -u firewalld -f

# Reload firewall
sudo firewall-cmd --reload
```

### Subscription Issues

```bash
# Check subscription status
sudo subscription-manager status

# Refresh subscriptions
sudo subscription-manager refresh

# List available subscriptions
sudo subscription-manager list --available
```

### Cloud-Init Issues

```bash
# Check cloud-init status
cloud-init status --long

# View cloud-init logs
sudo cat /var/log/cloud-init.log
sudo cat /var/log/cloud-init-output.log

# Re-run cloud-init (if needed)
sudo cloud-init clean
sudo cloud-init init
```

## Rocky Linux / AlmaLinux

Rocky Linux and AlmaLinux are 1:1 binary compatible with RHEL and work identically:

```bash
# Rocky Linux 9
wget https://download.rockylinux.org/pub/rocky/9/images/x86_64/Rocky-9-GenericCloud-Base.latest.x86_64.qcow2

# AlmaLinux 9
wget https://repo.almalinux.org/almalinux/9/cloud/x86_64/images/AlmaLinux-9-GenericCloud-latest.x86_64.qcow2
```

All Ansible playbooks and Terraform modules work without modification.

## Best Practices for RHEL

1. **Use Rocky/Alma for testing** - Save RHEL subscriptions for production
2. **Keep SELinux enforcing** - Don't disable it, create policies instead
3. **Use firewalld zones** - Organize rules by zone (public, internal, dmz)
4. **Register systems promptly** - Enable security updates
5. **Enable EPEL** - Access to additional packages
6. **Monitor audit logs** - `ausearch` and `aureport` are your friends
7. **Use ansible vault** - Encrypt RHEL subscription credentials
8. **Test updates** - Use CentOS Stream to preview upcoming RHEL changes

## Additional Resources

- [RHEL 9 Documentation](https://access.redhat.com/documentation/en-us/red_hat_enterprise_linux/9)
- [CIS RHEL 9 Benchmark](https://www.cisecurity.org/benchmark/red_hat_linux)
- [Rocky Linux](https://rockylinux.org/)
- [AlmaLinux](https://almalinux.org/)
- [Ansible Lockdown RHEL9-CIS](https://github.com/ansible-lockdown/RHEL9-CIS)

---

**Note:** This infrastructure fully supports RHEL as a first-class citizen. All features work identically to Ubuntu with automatic OS detection.
