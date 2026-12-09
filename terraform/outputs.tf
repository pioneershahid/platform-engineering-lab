output "platform_vm_id" {
  description = "Proxmox VM ID for the platform control plane."
  value       = proxmox_virtual_environment_vm.platform.vm_id
}

output "platform_vm_name" {
  description = "Name of the platform control-plane VM."
  value       = proxmox_virtual_environment_vm.platform.name
}

output "platform_vm_ipv4_address" {
  description = "IPv4 address of the K3s server."
  value       = proxmox_virtual_environment_vm.platform.ipv4_addresses[0][0]
}

output "worker_vm_id" {
  description = "Proxmox VM ID for the K3s agent."
  value       = proxmox_virtual_environment_vm.worker.vm_id
}

output "worker_vm_ipv4_addresses" {
  description = "IPv4 addresses reported for the K3s agent."
  value       = proxmox_virtual_environment_vm.worker.ipv4_addresses
}
