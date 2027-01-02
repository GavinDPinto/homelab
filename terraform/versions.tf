terraform {
  required_version = "~> 1.17"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.125.0"
    }
  }

  cloud {
    organization = "gavin-org"
    workspaces {
      name = "homelab"
    }
  }
}
