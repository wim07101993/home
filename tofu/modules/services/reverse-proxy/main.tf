locals {
  routers  = merge([for x in var.routing : x.routers]...)
  services = merge([for x in var.routing : x.services]...)
  middlewares = {
    for name, m in merge([for x in var.routing : x.middlewares]...) :
    name => { for kind, config in m : kind => config if config != null }
  }
  networks = toset([for x in var.routing : x.network if x.network != null])

  dashboard_rule = "Host(`${var.dashboard_host}`)"

  # IPv6 as well, unless the ports are for one address only. The provider
  # publishes on 0.0.0.0 alone when given no address.
  publish_addresses = var.listen_address == null ? ["0.0.0.0", "::"] : [var.listen_address]

  config_path = "/etc/traefik/traefik.yml"
}

resource "random_password" "dashboard" {
  length  = 32
  special = false
}

resource "docker_image" "traefik" {
  name         = "traefik:v3.8.0"
  keep_locally = true
}

# For the IPv6 visitors of a traefik published on every address. Docker
# forwards them to the container's IPv6 address, keeping theirs; a container
# without one gets them through docker-proxy, from the network's gateway.
resource "docker_network" "ipv6" {
  count = var.listen_address == null ? 1 : 0

  name = "traefik-ipv6"
  ipv6 = true

  # Both, with their gateways: Docker fills in what is left out, and the
  # provider then replaces the network on every plan. The IPv4 subnet is the
  # one Docker picked when the network was first created on bumba.
  ipam_config {
    subnet  = "fd5e:7a1b:9c2d:1::/64"
    gateway = "fd5e:7a1b:9c2d:1::1"
  }
  ipam_config {
    subnet  = "172.25.0.0/16"
    gateway = "172.25.0.1"
  }
}

resource "docker_container" "this" {
  name    = var.container_name
  image   = docker_image.traefik.image_id
  restart = "unless-stopped"

  user = "65532:65532"

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]

  command = ["--configFile=${local.config_path}"]

  dynamic "ports" {
    for_each = local.publish_addresses
    content {
      internal = 80
      external = var.http_port
      ip       = ports.value
    }
  }
  dynamic "ports" {
    for_each = var.https_port == null ? [] : local.publish_addresses
    content {
      internal = 443
      external = var.https_port
      ip       = ports.value
    }
  }

  # The certificates. A traefik without HTTPS, behind another one, gets none.
  dynamic "volumes" {
    for_each = var.https_port == null ? [] : ["/letsencrypt"]
    content {
      host_path      = "/docker-volumes/traefik/letsencrypt"
      container_path = volumes.value
    }
  }

  # One network per service, shared with traefik and nothing else, so a
  # compromised service cannot reach the others.
  dynamic "networks_advanced" {
    for_each = local.networks
    content {
      name = networks_advanced.value
    }
  }
  dynamic "networks_advanced" {
    for_each = docker_network.ipv6
    content {
      name = networks_advanced.value.name
    }
  }

  upload {
    file    = local.config_path
    content = file("${path.module}/${var.host}/traefik.yml")
  }

  upload {
    file = "/etc/traefik/dynamic.yml"
    content = yamlencode(merge({
      http = {
        # nonsensitive: a bcrypt hash of a 32-character random password is safe
        # to show, and keeping it visible keeps routing changes readable in plans.
        middlewares = merge(local.middlewares, {
          "dashboard-auth" = {
            basicAuth = { users = ["admin:${nonsensitive(random_password.dashboard.bcrypt_hash)}"] }
          }
        })
        routers = merge(
          {
            dashboard = {
              rule        = local.dashboard_rule
              service     = "api@internal"
              middlewares = ["dashboard-auth"]
            }
          },
          {
            for name, r in local.routers :
            name => merge(
              { rule = r.rule, service = r.service },
              length(r.middlewares) > 0 ? { middlewares = r.middlewares } : {},
            )
          },
        )
        services = local.services
      }
      }, length(var.tls_passthrough) == 0 ? {} : {
      tcp = {
        routers = {
          for name, p in var.tls_passthrough : name => {
            rule    = "HostSNIRegexp(`${p.host_regexp}`)"
            service = name
            tls     = { passthrough = true }
          }
        }
        services = {
          for name, p in var.tls_passthrough : name => {
            loadBalancer = {
              servers          = [{ address = p.address }]
              serversTransport = "proxy-protocol"
            }
          }
        }
        serversTransports = {
          "proxy-protocol" = { proxyProtocol = { version = 2 } }
        }
      }
    }))
  }
}

