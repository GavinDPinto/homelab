variable "vms" {
  description = "VMs to create: name => size"
  type = map(object({
    cores  = number
    memory = number # MB
    disk   = number # GB
    group  = string # Ansible inventory group
  }))
  default = {
    mon01 = { cores = 2, memory = 3072, disk = 20, group = "monitoring" }
    svc01 = { cores = 4, memory = 8192, disk = 60, group = "services" }
  }
}
