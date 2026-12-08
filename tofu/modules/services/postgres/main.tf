resource "docker_network" "client" {
  for_each = var.clients

  name       = "${var.name_prefix}db-${each.key}"
  driver     = "bridge"
  attachable = false
  ingress    = false
  ipv6       = false
}

resource "docker_image" "postgres" {
  # When changing the postgres version check whether databasus is still able
  # to make backups. It could be that the db-driver needs to be changed.
  name         = "postgres:19.0-alpine3.23"
  keep_locally = true
}

locals {
  # Whether a password was given, which says nothing about the password.
  password_from_tofu = nonsensitive(var.superuser_password != null)

  # The wrapper reads it from the first path; the second is the host file's
  # mount point, kept where it was so bumba's container is not replaced.
  password_file = local.password_from_tofu ? "/run/secrets/postgres_superuser_password" : "/run/secrets/db_password"
}

resource "docker_container" "this" {
  name    = "${var.name_prefix}db"
  image   = docker_image.postgres.image_id
  restart = "unless-stopped"

  # With a password from tofu, the image's entrypoint is wrapped: see
  # assert-superuser-password.sh, which re-applies the password on every start
  # instead of only at initdb. The image's CMD is repeated because docker drops
  # it when the entrypoint is replaced.
  entrypoint = local.password_from_tofu ? ["/bin/bash", "/usr/local/bin/assert-superuser-password.sh"] : null
  command    = local.password_from_tofu ? ["postgres"] : null

  # The entrypoint walks the data directory, which only postgres may read, as
  # root before gosu switches to postgres.
  capabilities {
    drop = ["ALL"]
    add  = ["CAP_DAC_READ_SEARCH", "CAP_SETGID", "CAP_SETUID"]
  }
  security_opts = ["no-new-privileges:true"]

  # In a new docker volume the data directory does not exist yet, and as root
  # the entrypoint would chown it once created, which needs CAP_CHOWN. As
  # postgres from the start, it creates the directory as its own.
  user = var.data_volume == null ? null : "70:70"

  env = compact([
    "PGUSER=postgres",
    "POSTGRES_PASSWORD_FILE=${local.password_file}",
    var.data_volume == null ? "PGDATA=/data/postgres" : "",
  ])

  ports {
    internal = 5432
    external = var.host_port
    ip       = var.host_ip
  }

  # A docker volume holds the image's whole /var/lib/postgresql, with the
  # image's own PGDATA in it.
  volumes {
    host_path      = var.data_volume == null ? "/docker-volumes/db/data" : null
    volume_name    = var.data_volume
    container_path = var.data_volume == null ? "/data/postgres" : "/var/lib/postgresql"
  }

  dynamic "volumes" {
    for_each = local.password_from_tofu ? [] : [local.password_file]
    content {
      host_path      = "/docker-volumes/db/db_password.txt"
      container_path = volumes.value
      read_only      = true
    }
  }

  dynamic "upload" {
    for_each = local.password_from_tofu ? [local.password_file] : []
    content {
      file    = upload.value
      content = var.superuser_password
    }
  }

  dynamic "upload" {
    for_each = local.password_from_tofu ? ["/usr/local/bin/assert-superuser-password.sh"] : []
    content {
      file       = upload.value
      content    = file("${path.module}/assert-superuser-password.sh")
      executable = true
    }
  }

  # One network per client, so clients reach postgres but not each other.
  dynamic "networks_advanced" {
    for_each = docker_network.client
    content {
      name    = networks_advanced.value.name
      aliases = [var.network_alias]
    }
  }

  # Block until the healthcheck passes. Without it tofu returns as soon as the
  # container is created, and the zitadel roles try to connect to a postgres
  # that is still starting. With a password from tofu, healthy also means the
  # wrapper has applied it, so the postgresql provider does not connect with
  # the new password while the cluster still has the old one.
  wait = true

  healthcheck {
    test         = local.password_from_tofu ? ["CMD-SHELL", "test -f /tmp/.superuser-password-asserted && pg_isready"] : ["CMD-SHELL", "pg_isready"]
    interval     = "10s"
    timeout      = "30s"
    retries      = 5
    start_period = "20s"
  }
}

output "network_names" {
  value = { for client, network in docker_network.client : client => network.name }
}
