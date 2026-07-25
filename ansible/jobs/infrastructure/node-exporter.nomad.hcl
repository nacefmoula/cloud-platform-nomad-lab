job "node-exporter" {
  datacenters = ["dc1"]
  type        = "system"

  group "exporter" {
    count = 1

    network {
      port "metrics" {
        static = 9100
      }
    }

    restart {
      attempts = 3
      interval = "10m"
      delay    = "15s"
      mode     = "delay"
    }

    task "node-exporter" {
      driver = "docker"

      config {
        image = "prom/node-exporter:v1.8.2"
        ports = ["metrics"]
      }

      service {
        name = "node-exporter"
        port = "metrics"

        tags = [
          "metrics",
          "prometheus",
          "infrastructure"
        ]

        check {
          name     = "Node Exporter Health"
          type     = "http"
          path     = "/"
          interval = "10s"
          timeout  = "2s"
        }
      }

      resources {
        cpu    = 100
        memory = 128
      }
    }
  }
}
