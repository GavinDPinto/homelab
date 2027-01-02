locals {
  # name => LAN IP: the address on eth0, as reported by the guest agent
  vm_ips = {
    for name, vm in proxmox_virtual_environment_vm.vm :
    name => vm.ipv4_addresses[index(vm.network_interface_names, "eth0")][0]
  }
}

output "vm_ips" {
  description = "Each VM's current LAN IP (DHCP, read from the guest agent)"
  sensitive   = true # hides the IPs in plans, which are public in CI
  value       = local.vm_ips
}
