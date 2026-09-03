job "registry" {
  datacenters = ["dc1"]
  type        = "service"

  constraint {
    attribute = "${attr.unique.hostname}"
    value     = "client1"
  }

  group "registry" {
    count = 1

    volume "registry" {
      type      = "host"
      read_only = false
      source    = "registry"
    }

    network {
      port "http" {
        static = 5000
      }
    }

    restart {
      attempts = 3
      interval = "10m"
      delay    = "15s"
      mode     = "delay"
    }

    task "registry" {
      driver = "docker"

      volume_mount {
        volume      = "registry"
        destination = "/var/lib/registry"
        read_only   = false
      }

      config {
        image = "registry:2"
        ports = ["http"]
      }

      env {
        REGISTRY_STORAGE_FILESYSTEM_ROOTDIRECTORY = "/var/lib/registry"
      }

      service {
        name = "registry"
        port = "http"

        tags = [
          "registry",
          "infrastructure",
          "traefik.enable=true",
          "traefik.http.routers.registry.rule=PathPrefix(`/v2`)"
        ]

        check {
          name     = "Registry HTTP API Health"
          type     = "http"
          path     = "/v2/"
          interval = "10s"
          timeout  = "2s"
        }
      }

      resources {
        cpu    = 300
        memory = 512
      }
    }
  }
}
