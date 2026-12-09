output "traefik" {
  value = {
    network = docker_network.traefik.name
    routers = {
      cardabase = {
        rule    = "Host(`${var.host}`)"
        service = "cardabase"
      }
    }
    services = {
      cardabase = { loadBalancer = { servers = [{ url = "http://cardabase:5054" }] } }
    }
  }
}
