output "vm_ids" {
  value = { for name, vm in proxmox_virtual_environment_vm.vm : name => vm.vm_id }
}

output "ansible_hosts" {
  description = "Addresses for the inventory"
  value       = { for name, vm in var.vms : name => split("/", vm.ipv4_cidr)[0] }
}
