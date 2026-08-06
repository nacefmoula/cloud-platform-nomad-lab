job "backend-api" {
  datacenters = ["dc1"]
  type        = "service"

  constraint {
    attribute = "${node.class}"
    value     = "worker"
  }

  group "api" {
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
        image           = "192.168.10.21:5000/backend-api:v1.0.0"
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

      vault {
        role     = "nomad-workloads"
        policies = ["app-readonly"]
      }

      template {
        data        = <<EOF
{{ with secret "secret/data/postgres" }}
POSTGRES_USER="{{ .Data.data.username }}"
POSTGRES_PASSWORD="{{ .Data.data.password }}"
POSTGRES_DB="{{ .Data.data.database }}"
{{ end }}
{{ range service "postgres" }}
POSTGRES_HOST="{{ .Address }}"
POSTGRES_PORT="{{ .Port }}"
{{ else }}
POSTGRES_HOST="postgres.service.consul"
POSTGRES_PORT="5432"
{{ end }}
{{ with secret "secret/data/redis" }}
REDIS_PASSWORD="{{ .Data.data.password }}"
{{ end }}
{{ range service "redis" }}
REDIS_HOST="{{ .Address }}"
REDIS_PORT="{{ .Port }}"
{{ else }}
REDIS_HOST="redis.service.consul"
REDIS_PORT="6379"
{{ end }}
PORT="{{ env "NOMAD_PORT_http" }}"
EOF
        destination = "secrets/file.env"
        env         = true
      }

      service {
        name = "backend-api"
        port = "http"

        tags = [
          "backend",
          "api",
          "metrics",
          "prometheus",
          "traefik.enable=true",
          "traefik.http.routers.backend-api.rule=PathPrefix(`/api`)"
        ]

        check {
          name     = "NestJS Backend HTTP Health"
          type     = "http"
          path     = "/api/health"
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
