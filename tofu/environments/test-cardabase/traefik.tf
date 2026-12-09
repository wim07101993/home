# HTTPS for *.cardabase.test.wvl.app. The app talks to the backend over https
# only.
#
# The names resolve to bumba, through the `*` record at Namecheap. bumba's
# traefik passes them through still encrypted (tls_passthrough in
# ../production/bumba.tf), so this traefik holds their certificates. It gets
# them with a TLS-ALPN-01 challenge, which arrives through that same
# passthrough, one name at a time.

resource "docker_image" "traefik" {
  name         = "traefik:v3.8.1"
  keep_locally = true
}

resource "docker_volume" "acme" {
  name = "test-cardabase-acme"
}

resource "docker_container" "traefik" {
  name    = "test-cardabase-traefik"
  image   = docker_image.traefik.image_id
  restart = "unless-stopped"

  # :8443 inside, so binding needs no NET_BIND_SERVICE.
  command = [
    "--entryPoints.websecure.address=:8443",
    "--entryPoints.websecure.asDefault=true",
    # bumba's traefik puts the client's address in a PROXY protocol header;
    # without it, every request would come from bumba.
    "--entryPoints.websecure.proxyProtocol.trustedIPs=${var.bumba_addr}",
    "--entryPoints.websecure.http.tls.certResolver=le",
    "--entryPoints.websecure.http.encodedCharacters.allowEncodedNullCharacter=false",
    "--global.aliasHeadersStrategy=delete",
    "--certificatesResolvers.le.acme.storage=/letsencrypt/acme.json",
    "--certificatesResolvers.le.acme.tlsChallenge=true",
    "--providers.file.filename=/etc/traefik/dynamic.yaml",
    "--log.level=INFO",
  ]

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]

  # Only on the tailnet address, for bumba. The port is reserved in
  # ../production/plop.tf.
  ports {
    internal = 8443
    external = 8444
    ip       = var.plop_addr
  }

  upload {
    file = "/etc/traefik/dynamic.yaml"
    content = yamlencode({
      http = {
        routers     = merge([for app in local.apps : app.routers]...)
        middlewares = merge([for app in local.apps : try(app.middlewares, {})]...)
        services    = merge([for app in local.apps : app.services]...)
      }
    })
  }

  volumes {
    volume_name    = docker_volume.acme.name
    container_path = "/letsencrypt"
  }

  dynamic "networks_advanced" {
    for_each = toset([for app in local.apps : app.network])
    content {
      name = networks_advanced.value
    }
  }
}

locals {
  # What everything in ./plop.tf asks traefik for.
  apps = [
    module.cardabase.traefik,
  ]
}
