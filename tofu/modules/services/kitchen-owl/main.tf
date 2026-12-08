resource "random_password" "jwt" {
  length  = 64
  special = false
}

resource "docker_image" "this" {
  name         = "tombursch/kitchenowl:v0.9.1"
  keep_locally = true
}

resource "docker_container" "this" {
  name    = "${var.name_prefix}kitchen-owl"
  image   = docker_image.this.image_id
  restart = "unless-stopped"

  env = [
    "FRONT_URL=https://${var.host}",
    "DISABLE_USERNAME_PASSWORD_LOGIN=true",

    "OIDC_ISSUER=${var.oidc.issuer_url}",
    "OIDC_NAME=Home",
    "OIDC_CLIENT_ID=${var.oidc.client_id}",
    "OIDC_CLIENT_SECRET=${var.oidc.client_secret}",

    "JWT_SECRET_KEY=${random_password.jwt.result}",

    "DB_DRIVER=postgresql",
    "DB_HOST=db",
    "DB_PORT=5432",
    "DB_NAME=${postgresql_database.this.name}",
    "DB_USER=${postgresql_role.this.name}",
    "DB_PASSWORD=${random_password.db.result}",
  ]

  # kitchenowl from the start, instead of the entrypoint's chown + gosu, which
  # needs CHOWN, SETUID and SETGID.
  user = "1000:1000"

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]

  dynamic "mounts" {
    for_each = var.data_path == null ? [] : [var.data_path]
    content {
      type   = "bind"
      source = mounts.value
      target = "/data"
    }
  }

  # Without var.data_path, the photos last until the container is replaced.
  tmpfs = var.data_path == null ? { "/data" = "mode=1777" } : null

  networks_advanced {
    name    = docker_network.traefik.name
    aliases = ["kitchen-owl"]
  }

  networks_advanced {
    name    = var.db_network
    aliases = ["kitchen-owl"]
  }
}

# Shared with traefik and nothing else.
resource "docker_network" "traefik" {
  name       = "${var.name_prefix}traefik-kitchen-owl"
  driver     = "bridge"
  attachable = false
  ingress    = false
  ipv6       = false
}
