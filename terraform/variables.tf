# ==========================================================
# Global Variables
# Cloud Platform - Terraform
# ==========================================================

# ----------------------------------------------------------
# Ubuntu Cloud Image
# ----------------------------------------------------------

variable "ubuntu_image_path" {
  description = "Path to the Ubuntu Cloud base image."
  type        = string
}

# ----------------------------------------------------------
# Libvirt Storage Pool
# ----------------------------------------------------------

variable "storage_pool" {
  description = "Libvirt storage pool used for VM disks."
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

# ----------------------------------------------------------
# SSH
# ----------------------------------------------------------

variable "ssh_username" {
  description = "Default SSH user."
  type        = string
}

variable "ssh_public_key" {
  description = "SSH public key used to access all virtual machines."
  type        = string
}

# ----------------------------------------------------------
# DNS
# ----------------------------------------------------------

variable "dns_servers" {
  description = "DNS servers configured on all virtual machines."
  type        = list(string)
}

# ----------------------------------------------------------
# Libvirt Networks
# ----------------------------------------------------------

variable "management_network" {
  description = "Management Libvirt network."
  type        = string
}

variable "cluster_network" {
  description = "Cluster Libvirt network."
  type        = string
}

variable "application_network" {
  description = "Application Libvirt network."
  type        = string
}
