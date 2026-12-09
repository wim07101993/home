# What runs on plop: Zitadel nextgen and its login, and production's apps
# signing in against it, with their postgres, all from the shared modules.
# Beside this file is what exists only in this environment: the Home project in
# nextgen (nextgen-project.tf) and the traefik everything arrives at.

module "postgres" {
  source = "../../modules/services/postgres"

  name_prefix = "zitadel-nextgen-"
  data_volume = docker_volume.db.name

  # For the postgresql provider, from the machine tofu runs on. Reserved in
  # ../production/plop.tf.
  host_ip            = var.plop_addr
  host_port          = local.db_port
  superuser_password = random_password.pg_superuser.result

  clients = ["nextgen", "donetick", "score", "kitchen-owl", "memos"]
}

locals {
  db_port = 5433
}

# Not under /docker-volumes: plop's daemon remaps user namespaces, so a host
# directory would need a tmpfiles rule in nix/hosts/plop.
resource "docker_volume" "db" {
  name = "zitadel-nextgen-db"
}

resource "random_password" "pg_superuser" {
  length  = 32
  special = false
}

module "nextgen" {
  source = "../../modules/services/zitadel-nextgen"

  image      = var.nextgen_image
  host       = local.hosts.server
  db_network = module.postgres.network_names["nextgen"]

  operator = {
    id    = "user_testadmin"
    team  = "team_testadmin"
    email = "admin@${local.domain}"
  }

  depends_on = [module.postgres]
}

# Built after the Home project exists, which needs the server reachable
# through traefik first.
module "nextgen_login" {
  source = "../../modules/services/zitadel-nextgen-login"

  host           = local.hosts.login
  project_id     = zitadel_project.home.id
  project_secret = zitadel_project.home.project_secret
  server_network = module.nextgen.network
}

# Only donetick and memo can sign anyone in yet: they call nextgen's endpoints
# by URL. The others need the issuer's openid-configuration, which nextgen does
# not serve yet; gatus, kitchen owl and File Browser cannot even start
# without it.

module "gatus" {
  source = "../../modules/services/gatus"

  name_prefix = "zitadel-nextgen-"
  host        = local.hosts.status
  oidc = {
    client_id     = "gatus-web"
    client_secret = random_password.client_secret["gatus-web"].result
  }
  must_run = false

  # Watches this environment.
  config = yamlencode({
    security = {
      oidc = {
        issuer-url    = local.issuer
        redirect-url  = "https://${local.hosts.status}/authorization-code/callback"
        client-id     = "$${GATUS_OIDC_CLIENT_ID}"
        client-secret = "$${GATUS_OIDC_CLIENT_SECRET}"
        scopes        = ["openid"]
        session-ttl   = "8h"
      }
    }
    endpoints = [
      {
        name       = "nextgen"
        group      = "test"
        url        = "https://${local.hosts.server}/readyz"
        interval   = "5m"
        conditions = ["[STATUS] == 200"]
      },
      {
        name       = "login"
        group      = "test"
        url        = "https://${local.hosts.login}"
        interval   = "5m"
        conditions = ["[STATUS] < 500"]
      },
      {
        name       = "donetick"
        group      = "test"
        url        = "https://${local.hosts.tasks}/api/v1/health"
        interval   = "5m"
        conditions = ["[STATUS] == 200"]
      },
      {
        name       = "score"
        group      = "test"
        url        = "https://${local.hosts.score}"
        interval   = "5m"
        conditions = ["[STATUS] == 200"]
      },
      {
        name       = "kitchen owl"
        group      = "test"
        url        = "https://${local.hosts.keuken}"
        interval   = "5m"
        conditions = ["[STATUS] == 200"]
      },
      {
        name       = "memo"
        group      = "test"
        url        = "https://${local.hosts.memo}"
        interval   = "5m"
        conditions = ["[STATUS] == 200"]
      },
      {
        name       = "drive"
        group      = "test"
        url        = "https://${local.hosts.drive}"
        interval   = "5m"
        conditions = ["[STATUS] == 200"]
      },
    ]
  })
}

module "donetick" {
  source = "../../modules/services/donetick"

  name_prefix = "zitadel-nextgen-"
  hosts       = [local.hosts.tasks]
  oidc = {
    client_id     = "donetick-app"
    client_secret = random_password.client_secret["donetick-app"].result
    auth_url      = "${local.issuer}/authorize"
    token_url     = "${local.oauth_back_end}/token"
    user_info_url = "${local.oauth_back_end}/userinfo"
  }

  db_network = module.postgres.network_names["donetick"]

  depends_on = [module.postgres]
}

module "score" {
  source = "../../modules/services/score"

  name_prefix = "zitadel-nextgen-"
  hosts = {
    web = [local.hosts.score]
    api = local.hosts.score_api
  }
  oidc = {
    discovery_endpoint = "${local.issuer}/.well-known/openid-configuration"
    healthz_endpoint   = "https://${local.hosts.server}/readyz"
    introspection_url  = "${local.oauth_back_end}/introspect"
    user_info_url      = "${local.oauth_back_end}/userinfo"
    web_client_id      = "score-web"
    native_client_id   = "score-native"
    api_client_id      = "score-api"
  }
  # Not a client of nextgen's, which has no API applications yet: the API
  # starts with it, and is refused when it uses it.
  api_client_secret = random_password.score_api_introspection.result

  db_network = module.postgres.network_names["score"]

  depends_on = [module.postgres]
}

module "kitchen_owl" {
  source = "../../modules/services/kitchen-owl"

  name_prefix = "zitadel-nextgen-"
  host        = local.hosts.keuken
  oidc = {
    issuer_url    = local.issuer
    client_id     = "kitchen-owl-web"
    client_secret = random_password.client_secret["kitchen-owl-web"].result
  }

  db_network = module.postgres.network_names["kitchen-owl"]

  depends_on = [module.postgres]
}

resource "random_password" "score_api_introspection" {
  length  = 48
  special = false
}

module "memo" {
  source = "../../modules/services/memo"

  name_prefix = "zitadel-nextgen-"
  host        = local.hosts.memo
  oidc = {
    client_id     = "memo-web"
    client_secret = random_password.client_secret["memo-web"].result
    auth_url      = "${local.issuer}/authorize"
    token_url     = "${local.oauth_back_end}/token"
    user_info_url = "${local.oauth_back_end}/userinfo"
    field_mapping = { identifier = "sub", display_name = "name", email = "email" }
  }

  db_network = module.postgres.network_names["memos"]
  db_address = { host = var.plop_addr, port = local.db_port }

  depends_on = [module.postgres]
}

module "file_browser" {
  source = "../../modules/services/file-browser"

  name_prefix = "zitadel-nextgen-"
  host        = local.hosts.drive
  oidc = {
    issuer_url    = local.issuer
    client_id     = "drive-web"
    client_secret = random_password.client_secret["drive-web"].result
  }

  # In memory, like its users: nothing of the family's.
  shares = [
    { dir = "test", name = "Test", default_enabled = true, read_only = false },
  ]
}
