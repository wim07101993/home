# --- the API ------------------------------------------------------------

locals {
  api_secrets = jsonencode({
    dbConnectionString = join(" ", [
      "user=${postgresql_role.this.name}",
      "password=${random_password.db.result}",
      "host=db",
      "port=5432",
      "dbname=${postgresql_database.this.name}",
      "sslmode=disable",
    ])

    tokenIntrospectionUrl = var.oidc.introspection_url
    userInfoUrl           = var.oidc.user_info_url
    # Sign-ins through the apps carry the roles in the generic claim; a service
    # user with a client-credentials token only in the one named after the
    # project. The API reads a comma-separated list since v0.13.0 (score#86).
    rolesKey = join(",", concat(
      ["urn:zitadel:iam:org:project:roles"],
      var.oidc.project_id == null ? [] : ["urn:zitadel:iam:org:project:${var.oidc.project_id}:roles"],
    ))
    tokenIntrospectionClientId     = var.oidc.api_client_id
    tokenIntrospectionClientSecret = var.api_client_secret
  })

  app_config = jsonencode({
    oidc = {
      discoveryEndpoint = var.oidc.discovery_endpoint
      healthzEndpoint   = var.oidc.healthz_endpoint
      rolesKey          = "urn:zitadel:iam:org:project:roles"
      scopes            = ["offline_access"]
      client = {
        clientId    = var.oidc.web_client_id
        redirectUri = "https://${var.hosts.web[0]}/redirect.html"
      }
      mobileClient = {
        clientId    = var.oidc.native_client_id
        redirectUri = "app.wvl.score://callback"
      }
      desktopClient = {
        clientId    = var.oidc.native_client_id
        redirectUri = "http://localhost:7005/"
      }
    }
    api = {
      baseUrl = "https://${var.hosts.api}"
    }
  })
}

resource "docker_image" "api" {
  name         = "wim07101993/score:v0.13.0"
  keep_locally = true
}

resource "docker_container" "api" {
  name    = "${var.name_prefix}score-api"
  image   = docker_image.api.image_id
  restart = "unless-stopped"

  command = ["--config=/run/secrets/score_api_secrets"]

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]

  dynamic "ports" {
    for_each = var.api_host_port == null ? [] : [var.api_host_port]
    content {
      internal = 7001
      external = ports.value
      ip       = var.tailscale_ip
    }
  }

  upload {
    file    = "/run/secrets/score_api_secrets"
    content = local.api_secrets
  }

  networks_advanced {
    name    = docker_network.traefik.name
    aliases = ["score-api"]
  }

  networks_advanced {
    name    = var.db_network
    aliases = ["score-api"]
  }
}

# --- the frontend -------------------------------------------------------

resource "docker_image" "web" {
  name         = "wim07101993/score-frontend:v0.13.0"
  keep_locally = true
}

resource "docker_container" "web" {
  name    = "${var.name_prefix}score-web-app"
  image   = docker_image.web.image_id
  restart = "unless-stopped"

  user = "101:101"
  tmpfs = {
    "/var/cache/nginx" = "uid=101,gid=101"
    "/run"             = "uid=101,gid=101"
  }

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]

  dynamic "ports" {
    for_each = var.web_host_port == null ? [] : [var.web_host_port]
    content {
      internal = 80
      external = ports.value
      ip       = var.tailscale_ip
    }
  }

  upload {
    file    = "/usr/share/nginx/html/assets/assets/config.json"
    content = local.app_config
  }

  networks_advanced {
    name    = docker_network.traefik.name
    aliases = ["score-web-app"]
  }

  healthcheck {
    test         = ["CMD", "curl", "-f", "http://localhost:80/"]
    interval     = "1m0s"
    timeout      = "30s"
    retries      = 5
    start_period = "20s"
  }
}

# The api, the frontend and traefik, nothing else.
resource "docker_network" "traefik" {
  name       = "${var.name_prefix}traefik-score"
  driver     = "bridge"
  attachable = false
  ingress    = false
  ipv6       = false
}
