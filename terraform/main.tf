# ==========================================================
# Ubuntu Base Volume
# ==========================================================

resource "libvirt_volume" "ubuntu_base" {

  name   = "ubuntu-24.04-base.qcow2"
  pool   = var.storage_pool
  source = var.ubuntu_image_path
  format = "qcow2"

}

# ==========================================================
# Virtual Machines
# ==========================================================

module "vm" {

  source = "./modules/vm"

  for_each = local.vms

  # --------------------------------------------------------
  # Virtual Machine
  # --------------------------------------------------------

  hostname  = each.value.hostname
  vcpu      = each.value.vcpu
  memory_mb = each.value.memory_mb
  disk_gb   = each.value.disk_gb

  # --------------------------------------------------------
  # Base Volume
  # --------------------------------------------------------

  base_volume_id = libvirt_volume.ubuntu_base.id
  storage_pool   = var.storage_pool

  # --------------------------------------------------------
  # Cloud-Init
  # --------------------------------------------------------

  cloudinit_templates_dir = var.cloudinit_templates_dir
  cloudinit_generated_dir = var.cloudinit_generated_dir

  network_template = each.value.network_template

  # --------------------------------------------------------
  # Networking
  # --------------------------------------------------------

  networks    = each.value.networks
  dns_servers = var.dns_servers

  # --------------------------------------------------------
  # SSH
  # --------------------------------------------------------

  ssh_username   = var.ssh_username
  ssh_public_key = var.ssh_public_key
}
