resource "docker_image" "this" {
  name         = "ghcr.io/cmintey/wishlist:v0.70.0"
  keep_locally = true
}

resource "docker_container" "this" {
  name    = "wishlist"
  image   = docker_image.this.image_id
  restart = "unless-stopped"

  env = [
    "ORIGIN=https://${var.host}",
    "DEFAULT_CURRENCY=EUR",

    # Zitadel only: accounts are made on first sign-in, for whoever the
    # project lets in. With no admin group, the first to sign in is admin.
    "SECURITY_DISABLE_PASSWORD_LOGIN=true",
    "ENABLE_SIGNUP=false",
    "OIDC_ENABLE=true",
    "OIDC_DISCOVERY_URL=${var.oidc.issuer_url}",
    "OIDC_CLIENT_ID=${var.oidc.client_id}",
    "OIDC_CLIENT_SECRET=${var.oidc.client_secret}",
    "OIDC_PROVIDER_NAME=Home",
    "OIDC_AUTO_REDIRECT=true",
    "OIDC_AUTO_REGISTER=true",
    "OIDC_ENABLE_SYNC=true",
  ]

  # The image has no USER and runs as root; nothing in it needs to. 1000 is its
  # node account.
  user = "1000:1000"

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]

  mounts {
    type   = "bind"
    source = "${var.data_path}/data"
    target = "/usr/src/app/data"
  }

  mounts {
    type   = "bind"
    source = "${var.data_path}/uploads"
    target = "/usr/src/app/uploads"
  }

  networks_advanced {
    name    = docker_network.traefik.name
    aliases = ["wishlist"]
  }
}

# Shared with traefik and nothing else.
resource "docker_network" "traefik" {
  name       = "traefik-wishlist"
  driver     = "bridge"
  attachable = false
  ingress    = false
  ipv6       = false
}
