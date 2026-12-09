output "traefik" {
  value = {
    network = docker_network.traefik.name
    routers = {
      memo = {
        rule    = "Host(`${var.host}`)"
        service = "memos"
      }
    }
    services = {
      memos = { loadBalancer = { servers = [{ url = "http://${var.name_prefix}memos:5230" }] } }
    }
  }
}
