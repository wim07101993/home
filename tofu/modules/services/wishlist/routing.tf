output "traefik" {
  value = {
    network = docker_network.traefik.name
    routers = {
      wishlist = {
        rule    = "Host(`${var.host}`)"
        service = "wishlist"
      }
    }
    services = {
      wishlist = { loadBalancer = { servers = [{ url = "http://wishlist:3280" }] } }
    }
  }
}
