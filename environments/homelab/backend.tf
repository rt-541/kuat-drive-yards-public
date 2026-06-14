# Terraform Backend Configuration
#
# This configuration uses local state storage, which is suitable for a homelab
# environment with a single user. For team collaboration, consider migrating
# to a remote backend like Terraform Cloud, S3, or Azure Storage.
#
# To migrate to remote backend later:
# 1. Uncomment and configure the backend block below
# 2. Run: terraform init -migrate-state

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    proxmox = {
      source  = "telmate/proxmox"
      version = "~> 2.9.14"
    }
  }

  # Local backend (default)
  # State file will be stored in terraform.tfstate

  # Example: Terraform Cloud backend (uncomment to use)
  # backend "remote" {
  #   organization = "your-organization"
  #   workspaces {
  #     name = "proxmox-homelab"
  #   }
  # }

  # Example: S3 backend (uncomment to use)
  # backend "s3" {
  #   bucket         = "your-terraform-state-bucket"
  #   key            = "proxmox/homelab/terraform.tfstate"
  #   region         = "us-east-1"
  #   encrypt        = true
  #   dynamodb_table = "terraform-state-lock"
  # }
}
