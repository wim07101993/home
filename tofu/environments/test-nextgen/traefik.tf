# HTTPS for *.nextgen.test.wvl.app. Nextgen sets its session cookies `Secure` on
# every host but a loopback one, so plain http would sign nobody in.
#
# The names resolve to bumba, through the `*` record at Namecheap. bumba's
# traefik passes them through still encrypted (tls_passthrough in
# ../production/bumba.tf), so this traefik holds their certificates. It gets
# them with a TLS-ALPN-01 challenge, which arrives through that same
# passthrough, one name at a time.

resource "docker_image" "traefik" {
  name         = "traefik:v3.8.3"
  keep_locally = true
}

resource "docker_volume" "acme" {
  name = "zitadel-nextgen-acme"
}

resource "docker_container" "traefik" {
  name    = "zitadel-nextgen-traefik"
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
    external = 8443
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

  # The server and its login share one.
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
    # module.nextgen.traefik,
    # module.nextgen_login.traefik,
    module.gatus.traefik,
    module.donetick.traefik,
    module.score.traefik,
    module.kitchen_owl.traefik,
    module.memo.traefik,
    module.file_browser.traefik,
  ]
}

# The zitadel provider talks to the server through traefik, from this machine.
# Until the certificate is issued, traefik serves its own self-signed one and
# every request fails, so wait for the real one first.
resource "terraform_data" "server_reachable" {
  triggers_replace = [docker_container.traefik.id, module.nextgen.container_id]

  provisioner "local-exec" {
    command = <<-EOT
      for i in $(seq 1 60); do
        curl -fsS -o /dev/null "https://${local.hosts.server}/readyz" && exit 0
        sleep 5
      done
      echo "https://${local.hosts.server} did not answer with a trusted certificate within 5 minutes" >&2
      exit 1
    EOT
  }
}
