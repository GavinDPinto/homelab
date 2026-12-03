variable "vms" {
  description = "VMs to create: name => size"
  type = map(object({
    cores = number
    memory = number # MB
    disk = number # GB
  }))
  default = {
    mon01 = { cores = 2, memory = 4096, disk = 20 }
    app01 = { cores = 1, memory = 1024, disk = 10 }
    app02 = { cores = 1, memory = 1024, disk = 10 }
  }
}