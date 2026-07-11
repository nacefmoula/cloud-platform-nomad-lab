job "hello-world" {

  datacenters = ["dc1"]

  type = "service"

  group "web" {

    count = 1

    network {

      port "http" {
        static = 8080
      }

    }

    task "nginx" {

      driver = "docker"

      config {

        image = "nginx:alpine"

        ports = ["http"]

      }

      resources {

        cpu    = 200

        memory = 128

      }

      service {

        name = "hello-world"

        port = "http"

      }

    }

  }

}
