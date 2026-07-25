job "frontend-ui" {
  datacenters = ["dc1"]
  type        = "service"

  constraint {
    attribute = "${node.class}"
    value     = "worker"
  }

  group "ui" {
    count = 2

    network {
      port "http" {
        to = 3000
      }
    }

    restart {
      attempts = 3
      interval = "10m"
      delay    = "15s"
      mode     = "delay"
    }

    update {
      max_parallel     = 1
      min_healthy_time = "10s"
      healthy_deadline = "5m"
      auto_revert      = true
    }

    task "server" {
      driver = "docker"

      config {
        image           = "192.168.10.21:5000/frontend-ui:v1.0.0"
        force_pull      = true
        ports           = ["http"]
        readonly_rootfs = true
        cap_drop        = ["ALL"]

        mount {
          type   = "tmpfs"
          target = "/tmp"
          tmpfs_options {
            size = 67108864
          }
        }
      }

      env {
        PORT = "${NOMAD_PORT_http}"
      }

      service {
        name = "frontend-ui"
        port = "http"

        tags = [
          "frontend",
          "ui",
          "traefik.enable=true",
          "traefik.http.routers.frontend-ui.rule=PathPrefix(`/`)"
        ]

        check {
          name     = "Next.js Frontend HTTP Health"
          type     = "http"
          path     = "/"
          interval = "10s"
          timeout  = "2s"
        }
      }

      resources {
        cpu    = 300
        memory = 256
      }
    }
  }
}
