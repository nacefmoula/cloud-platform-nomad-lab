job "postgres-backup" {
  datacenters = ["dc1"]
  type        = "batch"

  periodic {
    cron             = "0 2 * * *"
    prohibit_overlap = true
  }

  constraint {
    attribute = "${attr.unique.hostname}"
    value     = "client1"
  }

  group "backup" {
    count = 1

    task "dumper" {
      driver = "docker"

      config {
        image   = "postgres:16-alpine"
        command = "sh"
        args = [
          "-c",
          "PGPASSWORD=$POSTGRES_PASSWORD pg_dumpall -h $POSTGRES_HOST -p $POSTGRES_PORT -U $POSTGRES_USER | gzip > /alloc/data/backup.sql.gz && echo 'Periodic 24h backup dump complete.'"
        ]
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
{{ end }}
{{ range service "postgres" }}
POSTGRES_HOST="{{ .Address }}"
POSTGRES_PORT="{{ .Port }}"
{{ else }}
POSTGRES_HOST="postgres.service.consul"
POSTGRES_PORT="5432"
{{ end }}
EOF
        destination = "secrets/file.env"
        env         = true
      }

      resources {
        cpu    = 200
        memory = 128
      }
    }
  }
}
