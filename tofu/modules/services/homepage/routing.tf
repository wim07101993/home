output "traefik" {
  value = {
    network = docker_network.traefik.name
    routers = {
      homepage = {
        rule    = "Host(`${var.host}`)"
        service = "homepage"
      }
    }
    services = {
      homepage = { loadBalancer = { servers = [{ url = "http://homepage:3000" }] } }
    }
  }
}
