job "grafana" {
  datacenters = ["dc1"]
  type        = "service"

  constraint {
    attribute = "${node.class}"
    value     = "worker"
  }

  group "monitoring" {
    count = 1

    volume "grafana" {
      type      = "host"
      read_only = false
      source    = "grafana"
    }

    network {
      port "http" {
        static = 3000
      }
    }

    restart {
      attempts = 3
      interval = "10m"
      delay    = "15s"
      mode     = "delay"
    }

    task "grafana" {
      driver = "docker"

      volume_mount {
        volume      = "grafana"
        destination = "/var/lib/grafana"
        read_only   = false
      }

      config {
        image = "grafana/grafana:11.1.0"
        ports = ["http"]
      }

      vault {
        role     = "nomad-workloads"
        policies = ["app-readonly"]
      }

      template {
        data        = <<EOF
{{ with secret "secret/data/grafana" }}
GF_SECURITY_ADMIN_USER="{{ .Data.data.username }}"
GF_SECURITY_ADMIN_PASSWORD="{{ .Data.data.password }}"
{{ end }}
GF_SERVER_SERVE_FROM_SUB_PATH="true"
GF_SERVER_ROOT_URL="http://192.168.10.30/grafana/"
EOF
        destination = "secrets/file.env"
        env         = true
      }

      template {
        data        = <<EOF
apiVersion: 1

datasources:
  - name: Prometheus
    type: prometheus
    access: proxy
    url: http://prometheus.service.consul:9090
    isDefault: true
    editable: false
EOF
        destination = "local/datasources/prometheus.yaml"
      }

      env {
        GF_PATHS_PROVISIONING = "/local"
      }

      service {
        name = "grafana"
        port = "http"

        tags = [
          "monitoring",
          "grafana",
          "infrastructure",
          "traefik.enable=true",
          "traefik.http.routers.grafana.rule=PathPrefix(`/grafana`)"
        ]

        check {
          name     = "Grafana HTTP Health Check"
          type     = "http"
          path     = "/api/health"
          interval = "10s"
          timeout  = "2s"
        }
      }

      resources {
        cpu    = 500
        memory = 512
      }
    }
  }
}
