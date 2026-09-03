job "postgres" {
  datacenters = ["dc1"]
  type        = "service"

  constraint {
    attribute = "${attr.unique.hostname}"
    value     = "client1"
  }

  group "db" {
    count = 1

    volume "postgres" {
      type      = "host"
      read_only = false
      source    = "postgres"
    }

    network {
      port "db" {
        to = 5432
      }
    }

    restart {
      attempts = 3
      interval = "10m"
      delay    = "15s"
      mode     = "delay"
    }

    task "postgres" {
      driver = "docker"

      volume_mount {
        volume      = "postgres"
        destination = "/var/lib/postgresql/data"
        read_only   = false
      }

      config {
        image = "postgres:16-alpine"
        ports = ["db"]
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
PGDATA="/var/lib/postgresql/data/pgdata"
{{ end }}
EOF
        destination = "secrets/file.env"
        env         = true
      }

      service {
        name = "postgres"
        port = "db"

        tags = [
          "database",
          "postgres",
          "infrastructure"
        ]

        check {
          name     = "PostgreSQL TCP Check"
          type     = "tcp"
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
