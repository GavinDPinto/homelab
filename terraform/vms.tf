resource "proxmox_virtual_environment_vm" "vm" {
  for_each = var.vms

  name      = each.key
  node_name = "m710q"

  clone {
    vm_id = 9000 # the Debian 13 template (docs/06)
    full  = true # independent copy, not linked to the template
  }

  cpu {
    cores = each.value.cores
  }

  memory {
    dedicated = each.value.memory # MB
  }

  # Grow the template's own disk (scsi0) instead of adding a second one.
  disk {
    datastore_id = "local-lvm"
    interface    = "scsi0"
    file_format  = "raw"           # LVM storage only supports raw disks
    size         = each.value.disk # GB
  }

  # cloud-init settings, applied on each VM's first boot
  initialization {
    datastore_id = "local-lvm" # where Proxmox puts the cloud-init drive

    ip_config {
      ipv4 {
        address = "dhcp"
      }
    }

    user_account {
      username = "gavin"
      keys     = [trimspace(file("${path.module}/../ssh-keys/homelab.pub"))]
    }

    # Extra cloud-init config on the host: installs + starts qemu-guest-agent
    vendor_data_file_id = "local:snippets/qemu-guest-agent.yaml"
  }

  agent {
    enabled = true # Terraform waits for the agent to report an IP
  }

  stop_on_destroy = true

  lifecycle {
    prevent_destroy = true
    # Keys here only matter on first boot; Ansible manages them after that
    ignore_changes = [initialization[0].user_account]
  }
}
