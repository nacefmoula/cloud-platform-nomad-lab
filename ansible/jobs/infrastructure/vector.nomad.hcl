job "vector" {
  datacenters = ["dc1"]
  type        = "system"

  group "collector" {
    task "vector" {
      driver = "docker"

      env {
        NODE_NAME  = "${attr.unique.hostname}"
        DATACENTER = "${node.datacenter}"
      }

      config {
        image = "timberio/vector:0.38.0-alpine"
        args  = ["--config", "/local/vector.toml"]

        mount {
          type     = "bind"
          source   = "/var/lib/docker/containers"
          target   = "/var/lib/docker/containers"
          readonly = true
        }

        mount {
          type     = "bind"
          source   = "/var/run/docker.sock"
          target   = "/var/run/docker.sock"
          readonly = true
        }
      }

      template {
        data        = <<EOF
[sources.docker_logs]
type = "docker_logs"

[transforms.enrich_logs]
type = "remap"
inputs = ["docker_logs"]
source = '''
.node = get_env_var("NODE_NAME") ?? "unknown"
.datacenter = get_env_var("DATACENTER") ?? "unknown"
.service = to_string(.container_name) ?? "unknown"
'''

[sinks.loki_sink]
type = "loki"
inputs = ["enrich_logs"]
endpoint = "http://192.168.10.21:3100"
encoding.codec = "json"

[sinks.loki_sink.labels]
node = "{{ `{{ node }}` }}"
service = "{{ `{{ service }}` }}"
stream = "{{ `{{ stream }}` }}"
EOF
        destination = "local/vector.toml"
      }

      resources {
        cpu    = 100
        memory = 128
      }
    }
  }
}
