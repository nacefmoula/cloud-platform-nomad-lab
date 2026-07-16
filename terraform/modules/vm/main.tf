locals {

  network_ips = {
    for net in var.networks :
    net.network => net.ip
  }

}

# ==========================================================
# VM Disk
# ==========================================================

resource "libvirt_volume" "disk" {

  name = "${var.hostname}.qcow2"

  pool = var.storage_pool

  base_volume_id = var.base_volume_id

  size = var.disk_gb * 1024 * 1024 * 1024

}
# ==========================================================
# Cloud-Init - User Data
# ==========================================================

resource "local_file" "user_data" {

  filename = "${var.cloudinit_generated_dir}/${var.hostname}-user-data"

  file_permission      = "0644"
  directory_permission = "0755"

  content = templatefile(
    "${var.cloudinit_templates_dir}/user-data.tpl",
    {
      hostname       = var.hostname
      ssh_public_key = var.ssh_public_key
    }
  )
}
# ==========================================================
# Cloud-Init - Meta Data
# ==========================================================

resource "local_file" "meta_data" {

  filename             = "${var.cloudinit_generated_dir}/${var.hostname}-meta-data"
  file_permission      = "0644"
  directory_permission = "0755"
  content = templatefile(
    "${var.cloudinit_templates_dir}/meta-data.tpl",
    {
      instance_id = "cloud-platform-${var.hostname}"
      hostname    = var.hostname
    }
  )
}
# ==========================================================
# Cloud-Init - Network Configuration
# ==========================================================

resource "local_file" "network_config" {

  filename             = "${var.cloudinit_generated_dir}/${var.hostname}-network-config"
  file_permission      = "0644"
  directory_permission = "0755"
  content = templatefile(
    "${var.cloudinit_templates_dir}/${var.network_template}",
    {
      management_ip  = lookup(local.network_ips, "management", null)
      cluster_ip     = lookup(local.network_ips, "cluster", null)
      application_ip = lookup(local.network_ips, "application", null)

      dns_servers = var.dns_servers
    }
  )
}
# ==========================================================
# Cloud-Init ISO
# ==========================================================

resource "libvirt_cloudinit_disk" "cloudinit" {

  name = "${var.hostname}-cloudinit.iso"

  pool = var.storage_pool

  user_data      = local_file.user_data.content
  meta_data      = local_file.meta_data.content
  network_config = local_file.network_config.content
}
# ==========================================================
# Virtual Machine
# ==========================================================

resource "libvirt_domain" "vm" {

  name = var.hostname

  qemu_agent = true

  autostart = false

  memory = var.memory_mb

  vcpu = var.vcpu

  cpu {
    mode = "host-passthrough"
  }

  cloudinit = libvirt_cloudinit_disk.cloudinit.id

  disk {
    volume_id = libvirt_volume.disk.id
  }

  dynamic "network_interface" {

    for_each = var.networks

    content {
      network_name = network_interface.value.network
    }

  }

  console {
    type        = "pty"
    target_type = "serial"
    target_port = "0"
  }

  console {
    type        = "pty"
    target_type = "virtio"
    target_port = "1"
  }

  graphics {
    type     = "spice"
    autoport = true
  }

}
