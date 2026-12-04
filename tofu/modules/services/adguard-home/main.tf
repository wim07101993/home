locals {
  data_path = "/docker-volumes/adguard-home"
}

resource "docker_network" "this" {
  name       = "adguard-home"
  driver     = "bridge"
  attachable = false
  ingress    = false
  ipv6       = false
}

resource "random_password" "admin" {
  length  = 32
  special = false
}

# Kept on the host after an upgrade, so an instance can be started by hand from
# the previous version when the new one cannot be pulled.
resource "docker_image" "this" {
  name         = "adguard/adguardhome:${var.image_tag}"
  keep_locally = true
}

# Anything else here that replaces the container replaces it on plop and samson
# in the same apply: apply such a change with -target, one module at a time.
# Only the version is staggered for you, by the root's adguard.tf.

resource "docker_container" "this" {
  name    = "adguard-home"
  image   = docker_image.this.image_id
  restart = "unless-stopped"

  env = ["TZ=Europe/Brussels"]

  user = "65532:65532"

  # The binary carries cap_net_bind_service as a file capability, and the
  # kernel refuses to exec it when that is outside the bounding set.
  capabilities {
    drop = ["ALL"]
    add  = ["CAP_NET_BIND_SERVICE"]
  }
  security_opts = ["no-new-privileges:true"]

  ports {
    internal = 53
    external = var.dns_port
    protocol = "udp"
  }

  ports {
    internal = 53
    external = var.dns_port
    protocol = "tcp"
  }

  ports {
    internal = 3000
    external = var.host_port
  }

  volumes {
    host_path      = "${local.data_path}/conf"
    container_path = "/opt/adguardhome/conf"
  }

  # Only the first start of an empty conf uses the template. Copied over the
  # existing config on every new container, it reset AdGuard to no filters, no
  # rewrites and no .home upstream until config.tf ran again, which meant
  # recreating config.tf's resources, and the provider's Delete fails against
  # AdGuard 1.0.
  upload {
    file = "/opt/adguardhome/bootstrap.yaml"
    content = templatefile("${path.module}/AdGuardHome.yaml.tftpl", {
      password_hash = random_password.admin.bcrypt_hash
    })
  }
  entrypoint = [
    "/bin/sh", "-c",
    <<-EOT
      [ -e /opt/adguardhome/conf/AdGuardHome.yaml ] ||
        cp /opt/adguardhome/bootstrap.yaml /opt/adguardhome/conf/AdGuardHome.yaml
      exec /opt/adguardhome/AdGuardHome --no-check-update -c /opt/adguardhome/conf/AdGuardHome.yaml -w /opt/adguardhome/work
    EOT
  ]

  # Blocklists, query log and statistics.
  volumes {
    host_path      = "${local.data_path}/work"
    container_path = "/opt/adguardhome/work"
  }

  networks_advanced {
    name = docker_network.this.name
  }

  # So config.tf, which runs right after a create, finds the API up.
  wait = true

  healthcheck {
    test = ["CMD", "wget", "-q", "--spider", "http://127.0.0.1:3000/"]

    interval     = "1m0s"
    timeout      = "10s"
    retries      = 3
    start_period = "30s"
  }
}
