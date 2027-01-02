terraform {
  required_version = "~> 1.17"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.125.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.9"
    }
  }

  cloud {
    organization = "gavin-org"
    workspaces {
      name = "homelab"
    }
  }
}
