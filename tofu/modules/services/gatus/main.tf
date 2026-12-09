resource "docker_image" "this" {
  name         = "ghcr.io/twin/gatus:v5.38.0"
  keep_locally = true
}

resource "docker_container" "this" {
  name    = "${var.name_prefix}gatus"
  image   = docker_image.this.image_id
  restart = "unless-stopped"

  must_run = var.must_run

  memory      = 256
  memory_swap = 512

  # Running as root, gatus pings over a raw socket: icmp:// endpoints in
  # var.config need NET_RAW.
  capabilities {
    drop = ["ALL"]
    add  = ["CAP_NET_RAW"]
  }
  security_opts = ["no-new-privileges:true"]

  # What var.config refers to as ${GATUS_...}.
  env = concat(
    [
      "GATUS_OIDC_CLIENT_ID=${var.oidc.client_id}",
      "GATUS_OIDC_CLIENT_SECRET=${var.oidc.client_secret}",
    ],
    var.smtp == null ? [] : [
      "GATUS_SMTP_USERNAME=${var.smtp.username}",
      "GATUS_SMTP_PASSWORD=${var.smtp.password}",
    ],
    var.ntfy == null ? [] : [
      "GATUS_NTFY_URL=${var.ntfy.url}",
      "GATUS_NTFY_TOPIC=${var.ntfy.topic}",
      "GATUS_NTFY_TOKEN=${var.ntfy_token}",
    ],
  )

  # Reached by traefik over the shared network, and directly over tailscale so
  # the dashboard survives traefik being down. See var.tailscale_ip.
  dynamic "ports" {
    for_each = var.host_port == null ? [] : [var.host_port]
    content {
      internal = 8080
      external = ports.value
      ip       = var.tailscale_ip
    }
  }

  dynamic "mounts" {
    for_each = var.data_path == null ? [] : [var.data_path]
    content {
      type   = "bind"
      source = mounts.value
      target = "/data"
    }
  }

  networks_advanced {
    name    = docker_network.traefik.name
    aliases = ["gatus"]
  }

  dynamic "networks_advanced" {
    for_each = var.ntfy == null ? [] : [var.ntfy.network]
    content {
      name = networks_advanced.value
    }
  }

  # Gatus reads /config/config.yaml. Uploaded rather than bind-mounted: a bound
  # FILE (as opposed to its directory) does not reliably surface later edits to
  # the container, and editing it in place would put the running config out of
  # step with this repo anyway. Changing the file replaces the container, which
  # costs a few seconds and keeps history in the bind-mounted database.
  upload {
    file    = "/config/config.yaml"
    content = var.config
  }
}

# Shared with traefik and nothing else.
resource "docker_network" "traefik" {
  name       = "${var.name_prefix}traefik-gatus"
  driver     = "bridge"
  attachable = false
  ingress    = false
  ipv6       = false
}
