resource "proxmox_virtual_environment_vm" "vm" {
  for_each = var.vms

  name = each.key
  node_name = "m710q"

  clone {
    vm_id = 9000 # the Debian 13 template (docs/06)
    full = true # independent copy, not linked to the template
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
    file_format  = "raw" # LVM storage only supports raw disks
    size         = each.value.disk # GB
  }

  # Guest agent isn't installed yet (step 2.3)
  agent {
    enabled = false
  }

  stop_on_destroy = true
}