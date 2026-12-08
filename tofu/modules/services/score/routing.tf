output "traefik" {
  value = {
    network = docker_network.traefik.name
    # One router per name, called after its first label: score, partituren,
    # score-api.
    routers = merge(
      { for h in var.hosts.web : split(".", h)[0] => { rule = "Host(`${h}`)", service = "score-web-app" } },
      { (split(".", var.hosts.api)[0]) = { rule = "Host(`${var.hosts.api}`)", service = "score-api" } },
    )
    services = {
      "score-api"     = { loadBalancer = { servers = [{ url = "http://score-api:7001" }] } }
      "score-web-app" = { loadBalancer = { servers = [{ url = "http://score-web-app:80" }] } }
    }
  }
}
