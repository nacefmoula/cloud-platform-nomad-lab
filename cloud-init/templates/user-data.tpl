#cloud-config

# ==========================================================
# Cloud-Init Template
# Ubuntu Server 24.04 LTS
# Bootstrap initial des machines virtuelles
# ==========================================================

hostname: ${hostname}
preserve_hostname: false
manage_etc_hosts: true

timezone: Africa/Tunis

# ----------------------------------------------------------
# SSH
# ----------------------------------------------------------

disable_root: true
ssh_pwauth: false

# ----------------------------------------------------------
# Utilisateur principal
# ----------------------------------------------------------

users:
  - name: ubuntu
    gecos: Ubuntu User
    shell: /bin/bash
    groups:
      - adm
      - sudo
      - systemd-journal
    sudo: ALL=(ALL) NOPASSWD:ALL
    lock_passwd: true
    ssh_authorized_keys:
      - ${ssh_public_key}

# ----------------------------------------------------------
# Gestion des paquets
# ----------------------------------------------------------

package_update: true
package_upgrade: false
package_reboot_if_required: false

# ----------------------------------------------------------
# Outils système
# ----------------------------------------------------------

packages:
  - qemu-guest-agent
  - curl
  - wget
  - git
  - vim
  - htop
  - unzip
  - net-tools
  - dnsutils
  - ca-certificates
  - bash-completion

# ----------------------------------------------------------
# MOTD
# ----------------------------------------------------------

write_files:
  - path: /etc/motd
    owner: root:root
    permissions: "0644"
    content: |
      ===========================================================
           Cloud Platform - Nomad / Consul / Vault
      ===========================================================

      Hostname : ${hostname}

      Provisioned automatically by:
        • Cloud-Init
        • Terraform
        • Ansible

      Operating System:
        Ubuntu Server 24.04 LTS

      ===========================================================

# ----------------------------------------------------------
# Exécuté une seule fois
# ----------------------------------------------------------

runcmd:
  - systemctl enable --now qemu-guest-agent
  - apt-get clean

# ----------------------------------------------------------
# Fin
# ----------------------------------------------------------

final_message: |
  ===========================================================
  Cloud-Init provisioning completed successfully.

  Hostname : ${hostname}

  The virtual machine is ready for Terraform and Ansible.
  ===========================================================
