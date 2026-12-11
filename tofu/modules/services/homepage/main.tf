resource "docker_image" "this" {
  name         = "ghcr.io/gethomepage/homepage:v2.10.0"
  keep_locally = true
}

resource "docker_container" "this" {
  name    = "homepage"
  image   = docker_image.this.image_id
  restart = "unless-stopped"

  env = [
    "HOMEPAGE_ALLOWED_HOSTS=${var.host},${var.tailscale_ip}:${var.host_port}",
    "LOG_TARGETS=stdout",
  ]

  user = "1000:1000"

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]

  ports {
    internal = 3000
    external = var.host_port
    ip       = var.tailscale_ip
  }

  dynamic "upload" {
    for_each = fileset(var.config_dir, "*")
    content {
      file        = "/app/config/${upload.value}"
      source      = "${var.config_dir}/${upload.value}"
      source_hash = filesha256("${var.config_dir}/${upload.value}")
    }
  }

  dynamic "upload" {
    for_each = fileset("${path.module}/icons", "*.svg")
    content {
      file        = "/app/public/icons/${upload.value}"
      source      = "${path.module}/icons/${upload.value}"
      source_hash = filesha256("${path.module}/icons/${upload.value}")
    }
  }

  networks_advanced {
    name = docker_network.traefik.name
  }
}

resource "docker_network" "traefik" {
  name       = "traefik-homepage"
  driver     = "bridge"
  attachable = false
  ingress    = false
  ipv6       = false
}
