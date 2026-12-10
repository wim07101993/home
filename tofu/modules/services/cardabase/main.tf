# The cardabase backend (github.com/wim07101993/cardabase-app, backend/): the
# loyalty cards the app syncs. It migrates its database itself on start, and
# checks each request's access token against the issuer's keys.

locals {
  config = jsonencode({
    db = {
      connectionString = join(" ", [
        "user=${postgresql_role.this.name}",
        "password=${random_password.db.result}",
        "host=db",
        "port=5432",
        "dbname=${postgresql_database.this.name}",
        "sslmode=disable",
      ])
    }
    http = {
      port = 5054
    }
    auth = {
      issuer    = var.oidc.issuer
      audiences = var.oidc.audiences
    }
  })
}

resource "docker_image" "this" {
  name         = "wim07101993/cardabase-backend:v0.1.1"
  keep_locally = true
}

resource "docker_container" "this" {
  name    = "${var.name_prefix}cardabase"
  image   = docker_image.this.image_id
  restart = "unless-stopped"

  # The file's extension tells the server how to read it.
  command = ["-config", "/run/secrets/cardabase.json"]

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]

  upload {
    file    = "/run/secrets/cardabase.json"
    content = local.config
  }

  networks_advanced {
    name    = docker_network.traefik.name
    aliases = ["cardabase"]
  }

  networks_advanced {
    name    = var.db_network
    aliases = ["cardabase"]
  }
}

# The backend and traefik, nothing else.
resource "docker_network" "traefik" {
  name       = "${var.name_prefix}traefik-cardabase"
  driver     = "bridge"
  attachable = false
  ingress    = false
  ipv6       = false
}
