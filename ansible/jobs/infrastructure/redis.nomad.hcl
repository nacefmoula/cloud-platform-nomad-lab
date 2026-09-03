job "redis" {
  datacenters = ["dc1"]
  type        = "service"

  constraint {
    attribute = "${attr.unique.hostname}"
    value     = "client1"
  }

  group "cache" {
    count = 1

    volume "redis" {
      type      = "host"
      read_only = false
      source    = "redis"
    }

    network {
      port "redis" {
        to = 6379
      }
    }

    restart {
      attempts = 3
      interval = "10m"
      delay    = "15s"
      mode     = "delay"
    }

    task "redis" {
      driver = "docker"

      volume_mount {
        volume      = "redis"
        destination = "/data"
        read_only   = false
      }

      config {
        image = "redis:7-alpine"
        command = "redis-server"
        args = [
          "--appendonly", "yes",
          "--requirepass", "${REDIS_PASSWORD}"
        ]
        ports = ["redis"]
      }

      vault {
        role     = "nomad-workloads"
        policies = ["app-readonly"]
      }

      template {
        data        = <<EOF
{{ with secret "secret/data/redis" }}
REDIS_PASSWORD="{{ .Data.data.password }}"
{{ end }}
EOF
        destination = "secrets/file.env"
        env         = true
      }

      service {
        name = "redis"
        port = "redis"

        tags = [
          "cache",
          "redis",
          "infrastructure"
        ]

        check {
          name     = "Redis TCP Check"
          type     = "tcp"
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
