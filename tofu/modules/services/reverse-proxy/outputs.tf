output "dashboard_password" {
  value     = random_password.dashboard.result
  sensitive = true
}

# For a traefik in front of this one: each of this one's routes, with its own
# rule, forwarded here. This one keeps its middlewares and its services. Unset
# when the ports are published on every address, where there is nothing to
# forward to.
output "traefik" {
  value = var.listen_address == null ? null : {
    routers = merge(
      { "${var.host}-dashboard" = { rule = local.dashboard_rule, service = var.host } },
      { for name, r in local.routers : "${var.host}-${name}" => { rule = r.rule, service = var.host } },
    )
    services = {
      (var.host) = { loadBalancer = { servers = [{ url = "http://${var.listen_address}:${var.http_port}" }] } }
    }
  }
}
