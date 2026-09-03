job "minio" {
  datacenters = ["dc1"]
  type        = "service"

  constraint {
    attribute = "${attr.unique.hostname}"
    value     = "client1"
  }

  group "object-storage" {
    count = 1

    network {
      port "s3" {
        static = 9000
      }
      port "console" {
        static = 9001
      }
    }

    restart {
      attempts = 3
      interval = "10m"
      delay    = "15s"
      mode     = "delay"
    }

    task "server" {
      driver = "docker"

      config {
        image = "minio/minio:latest"
        args  = ["server", "/data", "--console-address", ":9001"]
        ports = ["s3", "console"]
      }

      vault {
        role     = "nomad-workloads"
        policies = ["app-readonly"]
      }

      template {
        data        = <<EOF
{{ with secret "secret/data/minio" }}
MINIO_ROOT_USER="{{ .Data.data.username }}"
MINIO_ROOT_PASSWORD="{{ .Data.data.password }}"
{{ else }}
MINIO_ROOT_USER="minioadmin"
MINIO_ROOT_PASSWORD="MinIOClusterSecure2026!"
{{ end }}
EOF
        destination = "secrets/file.env"
        env         = true
      }

      service {
        name = "minio"
        port = "s3"

        tags = [
          "infrastructure",
          "s3",
          "storage"
        ]

        check {
          name     = "MinIO S3 Health Check"
          type     = "http"
          path     = "/minio/health/live"
          interval = "10s"
          timeout  = "2s"
        }
      }

      service {
        name = "minio-console"
        port = "console"

        tags = [
          "infrastructure",
          "console",
          "traefik.enable=true",
          "traefik.http.routers.minio-console.rule=PathPrefix(`/minio`)"
        ]
      }

      resources {
        cpu    = 300
        memory = 256
      }
    }
  }
}
