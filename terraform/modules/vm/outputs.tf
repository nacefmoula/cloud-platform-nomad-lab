# ==========================================================
# VM Module Outputs
# ==========================================================

output "hostname" {
  description = "Virtual machine hostname."
  value       = libvirt_domain.vm.name
}

output "domain_id" {
  description = "Libvirt domain ID."
  value       = libvirt_domain.vm.id
}

output "volume_id" {
  description = "Virtual disk ID."
  value       = libvirt_volume.disk.id
}

output "volume_name" {
  description = "Virtual disk name."
  value       = libvirt_volume.disk.name
}
