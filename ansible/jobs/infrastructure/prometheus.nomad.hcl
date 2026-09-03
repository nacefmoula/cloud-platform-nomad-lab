job "prometheus" {
  datacenters = ["dc1"]
  type        = "service"

  constraint {
    attribute = "${attr.unique.hostname}"
    value     = "client1"
  }

  group "monitoring" {
    count = 1

    volume "prometheus" {
      type      = "host"
      read_only = false
      source    = "prometheus"
    }

    network {
      port "http" {
        static = 9090
      }
    }

    restart {
      attempts = 3
      interval = "10m"
      delay    = "15s"
      mode     = "delay"
    }

    task "prometheus" {
      driver = "docker"

      volume_mount {
        volume      = "prometheus"
        destination = "/prometheus"
        read_only   = false
      }

      config {
        image = "prom/prometheus:v2.54.1"
        args = [
          "--config.file=/local/prometheus.yml",
          "--storage.tsdb.path=/prometheus",
          "--web.enable-lifecycle"
        ]
        ports = ["http"]
      }

      template {
        data        = <<EOF
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9090']

  - job_name: 'nomad'
    metrics_path: '/v1/metrics'
    params:
      format: ['prometheus']
    static_configs:
      - targets: ['192.168.10.11:4646', '192.168.10.12:4646', '192.168.10.13:4646']

  - job_name: 'consul'
    metrics_path: '/v1/agent/metrics'
    params:
      format: ['prometheus']
    static_configs:
      - targets: ['192.168.10.11:8500', '192.168.10.12:8500', '192.168.10.13:8500']

  - job_name: 'traefik'
    static_configs:
      - targets: ['192.168.10.30:8080']

  - job_name: 'node-exporter'
    consul_sd_configs:
      - server: '192.168.10.11:8500'
        services: ['node-exporter']

  - job_name: 'consul-services'
    consul_sd_configs:
      - server: '192.168.10.11:8500'
        services: []
    relabel_configs:
      - source_labels: [__meta_consul_service_tags]
        regex: '.*(metrics|prometheus).*'
        action: keep
      - source_labels: [__meta_consul_service]
        target_label: service
EOF
        destination = "local/prometheus.yml"
        change_mode = "signal"
        change_signal = "SIGHUP"
      }

      service {
        name = "prometheus"
        port = "http"

        tags = [
          "monitoring",
          "prometheus",
          "infrastructure",
          "traefik.enable=true",
          "traefik.http.routers.prometheus.rule=PathPrefix(`/prometheus`)",
          "traefik.http.middlewares.prom-strip.stripprefix.prefixes=/prometheus",
          "traefik.http.routers.prometheus.middlewares=prom-strip@consulcatalog"
        ]

        check {
          name     = "Prometheus HTTP Health"
          type     = "http"
          path     = "/-/healthy"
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
