output "traefik" {
  value = {
    network = docker_network.traefik.name
    routers = {
      tasks = {
        rule    = join(" || ", [for h in local.hosts : "Host(`${h}`)"])
        service = "donetick"
      }
    }
    services = {
      donetick = { loadBalancer = { servers = [{ url = "http://donetick:2021" }] } }
    }
  }
}
