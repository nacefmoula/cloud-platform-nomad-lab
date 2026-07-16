# ==========================================================
# VM Module Variables
# ==========================================================

# ----------------------------------------------------------
# Virtual Machine
# ----------------------------------------------------------

variable "hostname" {
  description = "Virtual machine hostname."
  type        = string
}

variable "vcpu" {
  description = "Number of virtual CPUs."
  type        = number
}

variable "memory_mb" {
  description = "Memory allocated to the virtual machine (MB)."
  type        = number
}

variable "disk_gb" {
  description = "Virtual disk size (GB)."
  type        = number
}

# ----------------------------------------------------------
# Ubuntu Cloud Image
# ----------------------------------------------------------
variable "base_volume_id" {

  description = "Libvirt base volume used as backing image."

  type = string

}

variable "storage_pool" {
  description = "Libvirt storage pool."
  type        = string
}

# ----------------------------------------------------------
# Cloud-Init
# ----------------------------------------------------------

variable "cloudinit_templates_dir" {
  description = "Directory containing Cloud-Init templates."
  type        = string
}

variable "cloudinit_generated_dir" {
  description = "Directory where rendered Cloud-Init files are generated."
  type        = string
}

variable "network_template" {
  description = "Network configuration template."
  type        = string
}

# ----------------------------------------------------------
# Networking
# ----------------------------------------------------------

variable "networks" {
  description = "List of network interfaces."

  type = list(object({
    network = string
    ip      = string
  }))
}

# ----------------------------------------------------------
# SSH
# ----------------------------------------------------------

variable "ssh_username" {
  description = "Default SSH username."
  type        = string
}

variable "ssh_public_key" {
  description = "SSH public key injected into the virtual machine."
  type        = string
}
# ----------------------------------------------------------
# DNS
# ----------------------------------------------------------

variable "dns_servers" {
  description = "DNS servers."
  type        = list(string)
}
