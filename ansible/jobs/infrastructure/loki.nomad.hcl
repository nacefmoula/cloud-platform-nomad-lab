job "loki" {
  datacenters = ["dc1"]
  type        = "service"

  constraint {
    attribute = "${attr.unique.hostname}"
    value     = "client1"
  }

  group "logging" {
    count = 1

    network {
      port "http" {
        static = 3100
      }
    }

    restart {
      attempts = 3
      interval = "10m"
      delay    = "15s"
      mode     = "delay"
    }

    task "loki" {
      driver = "docker"

      config {
        image = "grafana/loki:3.0.0"
        ports = ["http"]
        args = [
          "-config.file=/etc/loki/local-config.yaml"
        ]
      }

      service {
        name = "loki"
        port = "http"

        tags = [
          "infrastructure",
          "logging",
          "loki",
          "traefik.enable=true",
          "traefik.http.routers.loki.rule=PathPrefix(`/loki`)"
        ]

        check {
          name     = "Loki HTTP Health Check"
          type     = "http"
          path     = "/ready"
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
