output "traefik" {
  value = {
    network = docker_network.traefik.name
    routers = {
      "it-tools" = {
        rule    = "Host(`${var.host}`)"
        service = "it-tools"
      }
    }
    services = {
      "it-tools" = { loadBalancer = { servers = [{ url = "http://it-tools:80" }] } }
    }
  }
}
