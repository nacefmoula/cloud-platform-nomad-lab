# ==========================================================
# Local Infrastructure Definition
# Cloud Platform - Terraform
# ==========================================================

locals {

  vms = {

    # ======================================================
    # Management Server
    # ======================================================

    management = {
      hostname         = "management"
      vcpu             = 2
      memory_mb        = 2048
      disk_gb          = 30
      network_template = "network-dual.tpl"

      networks = [
        {
          network = var.management_network
          ip      = "192.168.10.10"
        },
        {
          network = var.cluster_network
          ip      = "192.168.20.10"
        }
      ]
    }

    # ======================================================
    # Control Plane
    # ======================================================

    node1 = {
      hostname         = "node1"
      vcpu             = 2
      memory_mb        = 2048
      disk_gb          = 25
      network_template = "network-dual.tpl"

      networks = [
        {
          network = var.management_network
          ip      = "192.168.10.11"
        },
        {
          network = var.cluster_network
          ip      = "192.168.20.11"
        }
      ]
    }

    node2 = {
      hostname         = "node2"
      vcpu             = 2
      memory_mb        = 2048
      disk_gb          = 25
      network_template = "network-dual.tpl"

      networks = [
        {
          network = var.management_network
          ip      = "192.168.10.12"
        },
        {
          network = var.cluster_network
          ip      = "192.168.20.12"
        }
      ]
    }

    node3 = {
      hostname         = "node3"
      vcpu             = 2
      memory_mb        = 2048
      disk_gb          = 25
      network_template = "network-dual.tpl"

      networks = [
        {
          network = var.management_network
          ip      = "192.168.10.13"
        },
        {
          network = var.cluster_network
          ip      = "192.168.20.13"
        }
      ]
    }

    # ======================================================
    # Nomad Clients
    # ======================================================

    client1 = {
      hostname         = "client1"
      vcpu             = 2
      memory_mb        = 5120
      disk_gb          = 40
      network_template = "network-triple.tpl"

      networks = [
        {
          network = var.management_network
          ip      = "192.168.10.21"
        },
        {
          network = var.cluster_network
          ip      = "192.168.20.21"
        },
        {
          network = var.application_network
          ip      = "192.168.30.21"
        }
      ]
    }

    client2 = {
      hostname         = "client2"
      vcpu             = 2
      memory_mb        = 5120
      disk_gb          = 40
      network_template = "network-triple.tpl"

      networks = [
        {
          network = var.management_network
          ip      = "192.168.10.22"
        },
        {
          network = var.cluster_network
          ip      = "192.168.20.22"
        },
        {
          network = var.application_network
          ip      = "192.168.30.22"
        }
      ]
    }

    # ======================================================
    # Edge Server
    # ======================================================
    edge = {
      hostname  = "edge"
      vcpu      = 2
      memory_mb = 2048
      disk_gb   = 30

      network_template = "network-triple.tpl"

      networks = [
        {
          network = var.management_network
          ip      = "192.168.10.30"
        },
        {
          network = var.cluster_network
          ip      = "192.168.20.30"
        },
        {
          network = var.application_network
          ip      = "192.168.30.30"
        }
      ]
    }
  }
}
