# Kuat Drive Yards - Proxmox Infrastructure as Code

A Terraform-based Infrastructure as Code (IaC) solution for managing Proxmox VE clusters, virtual machines, and LXC containers. Built with modular design principles for easy customization and scalability.

> **Note:** This is my personal homelab, published as a reference. All IP addresses are private (RFC1918) and the `*.rt-541.io` hostnames resolve only on my LAN; the (Star Wars-themed) hostnames and account names are specific to my setup. Fork and adapt to your environment — provided as-is, no support or guarantees.

## Features

- **Modular Architecture**: Reusable Terraform modules for Linux VMs, LXC containers, and Kubernetes nodes
- **Cloud-Init Support**: Automated VM provisioning with cloud-init
- **CIS Level 1 Hardening**: Automated security hardening for Ubuntu and RHEL systems
- **LO-204 Management**: Unified Star Wars themed management account across all systems
- **Kubernetes Ready**: Pre-configured modules for K8s cluster deployment
- **Windows Management**: Remote management of Windows 11 clients via WinRM
- **CI/CD Integration**: GitHub Actions workflows for automated infrastructure deployment
- **Type Safety**: Full variable validation and type checking
- **Best Practices**: Following Terraform and Proxmox best practices

📋 **See [plans/IDEAS_AND_MILESTONES.md](plans/IDEAS_AND_MILESTONES.md) for future roadmap and ideas**

## Project Structure

```
kuat-drive-yards/
├── .github/workflows/       # CI/CD workflows
├── modules/                 # Reusable Terraform modules
│   ├── linux-vm/           # Linux VM module
│   ├── lxc-container/      # LXC container module
│   └── k8s-node/           # Kubernetes node module
├── environments/            # Environment-specific configurations
│   └── homelab/            # Homelab environment
├── ansible/                # Ansible playbooks and roles
│   ├── playbooks/          # CIS hardening, package management
│   └── group_vars/         # Configuration variables
├── templates/              # Cloud-init and configuration templates
│   └── cloud-init/         # Cloud-init templates
├── plans/                  # Roadmap and ideas
│   └── IDEAS_AND_MILESTONES.md  # Roadmap and milestones
└── README.md               # This file
```

## Prerequisites

### Required

- **Proxmox VE**: Version 7.x or 8.x
- **Terraform**: Version >= 1.6.0 ([Download](https://www.terraform.io/downloads))
- **Proxmox API Token**: With appropriate permissions
- **Cloud-Init Template**: Pre-configured VM template (see setup below)
- **SSH Key Pair**: For VM/container authentication

### Recommended

- **Git**: For version control
- **GitHub Account**: For CI/CD (optional)

## Quick Start

### 1. Clone the Repository

```bash
git clone <your-repo-url>
cd kuat-drive-yards/environments/homelab
```

### 2. Create Proxmox API Token

In Proxmox web UI:
1. Navigate to **Datacenter → Permissions → API Tokens**
2. Click **Add**
3. User: `terraform@pam` (or your preferred user)
4. Token ID: `terraform_token`
5. Uncheck **Privilege Separation**
6. Click **Add**
7. **IMPORTANT**: Copy the generated secret (you won't see it again!)

Required permissions for the user:
- VM.Allocate
- VM.Config.*
- Datastore.AllocateSpace
- SDN.Use (if using SDN)

### 3. Create Cloud-Init VM Template

#### Option A: Ubuntu Cloud Image

```bash
# SSH into your Proxmox host

# Download Ubuntu cloud image
wget https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64.img

# Create VM
qm create 9000 \
  --name ubuntu-cloud-template \
  --memory 2048 \
  --cores 2 \
  --net0 virtio,bridge=vmbr0

# Import disk
qm importdisk 9000 jammy-server-cloudimg-amd64.img local-lvm

# Attach disk
qm set 9000 --scsihw virtio-scsi-pci --scsi0 local-lvm:vm-9000-disk-0

# Add cloud-init drive
qm set 9000 --ide2 local-lvm:cloudinit

# Set boot disk
qm set 9000 --boot c --bootdisk scsi0

# Add serial console
qm set 9000 --serial0 socket --vga serial0

# Enable QEMU guest agent
qm set 9000 --agent enabled=1

# Convert to template
qm template 9000
```

#### Option B: Debian Cloud Image

```bash
# Download Debian cloud image
wget https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2

# Follow similar steps as Ubuntu, adjusting the image name
```

### 4. Download LXC Templates

In Proxmox web UI:
1. Navigate to your storage → **CT Templates**
2. Click **Templates**
3. Download: **ubuntu-22.04-standard** (or your preferred template)

### 5. Configure Terraform Variables

```bash
# Copy example configuration
cp terraform.tfvars.example terraform.tfvars

# Edit with your values
vim terraform.tfvars
```

Required variables:
- `proxmox_api_url`: Your Proxmox API endpoint
- `proxmox_api_token_id`: API token ID from step 2
- `proxmox_api_token_secret`: API token secret from step 2
- `ssh_public_key`: Your SSH public key content

### 6. Initialize and Deploy

```bash
# Initialize Terraform
terraform init

# Validate configuration
terraform validate

# Preview changes
terraform plan

# Apply infrastructure
terraform apply
```

## LO-204 Unified Management Account

This infrastructure uses **LO-204**, a unified Star Wars themed droid management account, for consistent access across all Linux systems (Ubuntu, RHEL, Rocky, Alma, Debian).

### Why LO-204?

- **Consistency**: Same username across all systems, regardless of distribution
- **Security**: SSH key authentication only, no password access
- **Auditing**: Centralized account for all infrastructure management
- **Automation**: Simplified Ansible and Terraform configurations

### Account Details

- **Username**: `lo204`
- **Full Name**: LO-204 Droid Management Account
- **Authentication**: SSH keys only (password disabled)
- **Privileges**: Full sudo access without password prompts
- **Groups**: sudo, adm, systemd-journal (Ubuntu) or wheel, adm (RHEL)

### For New VMs

New VMs automatically get the lo204 account via cloud-init. Use the template:

```bash
# Reference the LO-204 cloud-init template
template_name = "ubuntu-cloud-template"  # Configure with user-data-lo204.yml
```

See [templates/cloud-init/user-data-lo204.yml](templates/cloud-init/user-data-lo204.yml) for the cloud-init configuration.

### For Existing Systems

Run the account creation playbook on existing systems:

```bash
cd ansible

# Create lo204 account on all systems
ansible-playbook playbooks/create_lo204_account.yml -i inventory/ -u ubuntu

# Or for RHEL systems
ansible-playbook playbooks/create_lo204_account.yml -i inventory/ -u cloud-user

# Add your SSH keys to the playbook variables first!
```

### SSH Access

```bash
# Connect to any managed system
ssh lo204@<vm-ip-address>

# Example
ssh lo204@192.168.1.101

# Run sudo commands (no password required)
ssh lo204@192.168.1.101 "sudo systemctl status sshd"
```

### Ansible Configuration

Ansible is pre-configured to use lo204:

```ini
# ansible/ansible.cfg
[defaults]
remote_user = lo204
```

All playbooks will automatically use the lo204 account unless overridden.

## Usage Examples

### Deploy a Single Linux VM

Edit `environments/homelab/main.tf` and add:

```hcl
module "web_server" {
  source = "../../modules/linux-vm"

  vm_name      = "web-server-01"
  vm_id        = 7001
  target_node  = "pve"

  cores     = 2
  memory    = 2048
  disk_size = "30G"
  storage   = "local-lvm"

  network_bridge = "vmbr0"
  ip_address     = "192.168.1.200/24"
  gateway        = "192.168.1.1"

  template_name = "ubuntu-cloud-template"
  ssh_keys      = [var.ssh_public_key]

  tags = ["web", "production"]
}
```

### Deploy LXC Container

```hcl
module "monitoring" {
  source = "../../modules/lxc-container"

  hostname    = "monitoring"
  vmid        = 9010
  target_node = "pve"

  cores       = 2
  memory      = 2048
  rootfs_size = "20G"
  storage     = "local-lvm"

  network_bridge = "vmbr0"
  ip_address     = "192.168.1.60/24"
  gateway        = "192.168.1.1"

  ostemplate   = "local:vztmpl/ubuntu-22.04-standard_22.04-1_amd64.tar.zst"
  unprivileged = true
  ssh_keys     = [var.ssh_public_key]

  tags = ["monitoring", "prometheus"]
}
```

### Deploy Kubernetes Cluster

The default configuration in `main.tf` includes:
- 3 control plane nodes (k8s-cp-1, k8s-cp-2, k8s-cp-3)
- 3 worker nodes (k8s-worker-1, k8s-worker-2, k8s-worker-3)

To deploy:

```bash
cd environments/homelab
terraform apply
```

After VMs are created, initialize Kubernetes:

```bash
# SSH into first control plane node
ssh lo204@192.168.1.101

# Initialize cluster (on k8s-cp-1 only)
sudo kubeadm init \
  --control-plane-endpoint=192.168.1.101:6443 \
  --upload-certs \
  --pod-network-cidr=10.244.0.0/16

# Follow the output to join other nodes
```

## CI/CD Setup

### GitHub Actions

The repository includes two workflows:

1. **terraform-plan.yml**: Runs on pull requests
   - Validates Terraform syntax
   - Runs `terraform plan`
   - Comments plan output on PR

2. **terraform-apply.yml**: Runs on merge to main
   - Applies infrastructure changes
   - Posts deployment summary

#### Setup

1. Add repository secrets in GitHub:
   - Settings → Secrets and variables → Actions → New repository secret

Required secrets:
- `PROXMOX_VE_ENDPOINT`: Your Proxmox API URL
- `PROXMOX_VE_API_TOKEN_ID`: API token ID
- `PROXMOX_VE_API_TOKEN_SECRET`: API token secret

2. Configure environment protection (recommended):
   - Settings → Environments → New environment: "production"
   - Add required reviewers
   - Add deployment protection rules

3. Push to main branch to trigger deployment

## Common Tasks

### Add a New VM

1. Add module block to `environments/homelab/main.tf`
2. Run `terraform plan` to preview
3. Run `terraform apply` to create
4. Access via SSH: `ssh user@<ip-address>`

### Destroy a VM

```bash
# Destroy specific resource
terraform destroy -target=module.web_server

# Or remove from configuration and run
terraform apply
```

### Modify VM Resources

1. Edit module parameters in `main.tf`
2. Run `terraform apply`
3. **Note**: Some changes require VM recreation

### Update All VMs

```bash
terraform apply -refresh=true
```

## Troubleshooting

### Authentication Errors

```
Error: error creating authentication: error performing authentication: authentication failed
```

**Solution**:
- Verify API token has correct permissions
- Check token hasn't expired
- Ensure `proxmox_tls_insecure = true` if using self-signed certificates

### Cloud-Init Not Working

**Solution**:
- Verify cloud-init drive is attached to template
- Check QEMU guest agent is installed and running
- Review cloud-init logs: `sudo cloud-init status --long`

### IP Address Conflicts

```
Error: unable to create VM: IP address already in use
```

**Solution**:
- Check IP addressing in `main.tf`
- Ensure VM IDs are unique
- Verify network configuration

### Module Not Found

```
Error: Module not installed
```

**Solution**:
```bash
terraform init -upgrade
```

### State Lock Issues

```
Error: Error acquiring the state lock
```

**Solution**:
```bash
# Remove lock (use with caution!)
terraform force-unlock <lock-id>
```

## Advanced Configuration

### Remote State Backend

Edit `environments/homelab/backend.tf`:

```hcl
terraform {
  backend "s3" {
    bucket         = "my-terraform-state"
    key            = "proxmox/homelab/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "terraform-state-lock"
  }
}
```

Then run:
```bash
terraform init -migrate-state
```

### Multiple Environments

Create new environment:

```bash
cp -r environments/homelab environments/production
cd environments/production
# Modify variables and main.tf as needed
terraform init
terraform apply
```

### Custom VM Sizes

Edit `terraform.tfvars`:

```hcl
vm_size_custom = {
  cores  = 8
  memory = 16384
  disk   = "100G"
}
```

## Module Documentation

### Linux VM Module

See [modules/linux-vm/variables.tf](modules/linux-vm/variables.tf) for all input variables.

Key parameters:
- `vm_name`: VM hostname
- `vm_id`: Unique Proxmox VMID
- `cores`, `memory`, `disk_size`: Resource allocation
- `ip_address`: Static IP with CIDR
- `template_name`: Cloud-init template to clone

### LXC Container Module

See [modules/lxc-container/variables.tf](modules/lxc-container/variables.tf) for all input variables.

Key parameters:
- `hostname`: Container hostname
- `vmid`: Unique Proxmox VMID
- `ostemplate`: LXC template path
- `unprivileged`: Security setting
- `features`: Container capabilities (nesting, fuse, etc.)

### K8s Node Module

See [modules/k8s-node/variables.tf](modules/k8s-node/variables.tf) for all input variables.

Extends linux-vm module with K8s-specific configurations.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Submit a pull request

## License

MIT License - see LICENSE file for details

## Acknowledgments

- [Telmate Proxmox Provider](https://github.com/Telmate/terraform-provider-proxmox)
- [Proxmox VE](https://www.proxmox.com/en/proxmox-ve)
- [Terraform](https://www.terraform.io/)

## Support

For issues and questions:
- Open an issue in this repository
- Check Proxmox forums
- Review Terraform documentation

---

**Note**: This is a homelab project. Always test changes in a non-production environment first.
