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

    tokenIntrospectionUrl          = "https://auth.wvl.app/oauth/v2/introspect"
    userInfoUrl                    = "https://auth.wvl.app/oidc/v1/userinfo"
    rolesKey                       = "urn:zitadel:iam:org:project:roles"
    tokenIntrospectionClientId     = zitadel_application_api.api.client_id
    tokenIntrospectionClientSecret = zitadel_application_api.api.client_secret
  })

  app_config = jsonencode({
    oidc = {
      discoveryEndpoint = "https://auth.wvl.app/.well-known/openid-configuration"
      healthzEndpoint   = "https://auth.wvl.app/auth/v1/healthz"
      rolesKey          = "urn:zitadel:iam:org:project:roles"
      scopes            = ["offline_access"]
      client = {
        clientId    = zitadel_application_oidc.web.client_id
        redirectUri = "https://score.wvl.app/redirect.html"
      }
      mobileClient = {
        clientId    = zitadel_application_oidc.native.client_id
        redirectUri = "app.wvl.score://callback"
      }
      desktopClient = {
        clientId    = zitadel_application_oidc.native.client_id
        redirectUri = "http://localhost:7005/"
      }
    }
    api = {
      baseUrl = "https://score-api.wvl.app"
    }
  })
}

resource "docker_image" "api" {
  name         = "wim07101993/score:v0.8.0"
  keep_locally = true
}

resource "docker_container" "api" {
  name    = "score-api"
  image   = docker_image.api.image_id
  restart = "unless-stopped"

  command = ["--config=/run/secrets/score_api_secrets"]

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]

  ports {
    internal = 7001
    external = var.api_host_port
    ip       = var.tailscale_ip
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
  name         = "wim07101993/score-frontend:v0.8.0"
  keep_locally = true
}

resource "docker_container" "web" {
  name    = "score-web-app"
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

  ports {
    internal = 80
    external = var.web_host_port
    ip       = var.tailscale_ip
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
  name       = "traefik-score"
  driver     = "bridge"
  attachable = false
  ingress    = false
  ipv6       = false
}
