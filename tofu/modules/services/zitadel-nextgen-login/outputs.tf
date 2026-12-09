output "traefik" {
  value = {
    network = var.server_network
    routers = {
      login = {
        rule    = "Host(`${var.host}`)"
        service = "login"
      }
    }
    services = {
      login = { loadBalancer = { servers = [{ url = "http://login:3000" }] } }
    }
  }
}
