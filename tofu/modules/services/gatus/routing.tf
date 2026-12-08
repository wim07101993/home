output "traefik" {
  value = {
    network = docker_network.traefik.name
    routers = {
      status = {
        rule    = "Host(`${var.host}`)"
        service = "gatus"
      }
    }
    services = {
      gatus = { loadBalancer = { servers = [{ url = "http://gatus:8080" }] } }
    }
  }
}
