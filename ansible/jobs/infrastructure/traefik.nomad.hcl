job "traefik" {

  datacenters = [
    "dc1"  ]

  type = "service"

  group "traefik" {

    count = 1

    shutdown_delay = "5s"

    constraint {

      attribute = "${node.class}"

      value = "edge"

    }

    restart {

      attempts = 3

      interval = "30m"

      delay = "15s"

      mode = "fail"

    }

    update {

      max_parallel = 1

      min_healthy_time = "10s"

      healthy_deadline = "5m"

      auto_revert = true


    }

    network {

      port "http" {

        static = 80

      }

      port "https" {

        static = 443

      }

      port "dashboard" {

        static = 8080

      }

    }

    task "traefik" {

      driver = "docker"

      config {

        image = "traefik:v3.5"

        ports = [
          "http",
          "https",
          "dashboard"
        ]

        volumes = [
          "local/traefik.yml:/etc/traefik/traefik.yml"
        ]

      }

      template {

        destination = "local/traefik.yml"

        change_mode = "restart"

        data = <<EOF
global:
  checkNewVersion: false
  sendAnonymousUsage: false

log:
  level: INFO

api:
  dashboard: true
  insecure: true

metrics:
  prometheus:
    addEntryPointsLabels: true
    addServicesLabels: true
    addRoutersLabels: true

entryPoints:

  web:
    address: ":80"

  websecure:
    address: ":443"

  traefik:
    address: ":8080"

providers:

  nomad:
    endpoint:
      address: 'http://192.168.10.11:4646'
    exposedByDefault: false
    refreshInterval: "5s"

  consulCatalog:
    endpoint:
      address: 'http://192.168.10.11:8500'
    exposedByDefault: false
    refreshInterval: "5s"

ping: {}

accessLog: {}

EOF

      }

      service {

        name = "traefik"

        port = "dashboard"

        tags = [

          "metrics",
          "prometheus",
          "infrastructure",
          "traefik.enable=false"

        ]

        check {

          name = "Traefik HTTP"

          type = "http"

          path = "/ping"

          interval = "10s"

          timeout = "2s"

        }

      }

      resources {

        cpu = 500

        memory = 256

      }

    }

  }

}
