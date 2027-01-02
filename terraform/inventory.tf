# The Ansible inventory for my laptop. It's an output instead of a file, so
# plans in CI don't print the VMs' IPs. To save it, run in terraform/:
# terraform output -raw ansible_inventory > ../ansible/inventory.ini
output "ansible_inventory" {
  description = "Ansible inventory with the VMs' current LAN IPs"
  sensitive   = true
  value = templatefile("${path.module}/inventory.tftpl", {
    vms    = var.vms
    vm_ips = local.vm_ips
  })
}
