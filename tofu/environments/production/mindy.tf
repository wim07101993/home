locals {
  mindy_ports = {
    traefik_http    = 80
    immich          = 2283
    smtp_relay      = 2525
    homepage        = 3001
    score_web       = 3006
    memos           = 5230
    postgres        = 5432
    immich_postgres = 5434
    score_api       = 7001
    filebrowser     = 8900
    backrest        = 9898
  }
}

check "mindy_unique_ports" {
  assert {
    condition     = length(values(local.mindy_ports)) == length(distinct(values(local.mindy_ports)))
    error_message = "two services in mindy.tf are published on the same host port"
  }
}

module "smtp_relay_mindy" {
  source = "../../modules/services/smtp-relay"

  providers = {
    docker = docker.mindy
  }

  login     = "mindy"
  host_port = local.mindy_ports.smtp_relay
}

module "mindy_traefik" {
  source = "../../modules/services/reverse-proxy"

  providers = {
    docker = docker.mindy
  }

  host           = "mindy"
  container_name = "traefik"
  dashboard_host = local.hosts.traefik_mindy

  routing = [
    module.file_browser.traefik,
    module.immich.traefik,
    module.homepage.traefik,
    module.it_tools.traefik,
    module.kitchen_owl.traefik,
    module.memo.traefik,
    module.donetick.traefik,
    module.score.traefik,
    module.wishlist.traefik,
  ]

  # Internal: plain HTTP on the private network, behind bumba's traefik, which
  # terminates TLS for these sites too.
  listen_address = module.hetzner.private_addresses.mindy
  http_port      = local.mindy_ports.traefik_http
}

module "it_tools" {
  source = "../../modules/services/it-tools"

  providers = {
    docker = docker.mindy
  }

  host = local.hosts.it_tools
}

# The cluster's superuser. Was typed in from /docker-volumes/db/db_password.txt
# on mindy; that file is no longer read.
resource "random_password" "mindy_pg_superuser" {
  length  = 32
  special = false
}

module "mindy_postgres" {
  source = "../../modules/services/postgres"

  providers = {
    docker = docker.mindy
  }

  host_ip            = var.mindy_addr
  host_port          = local.mindy_ports.postgres
  superuser_password = random_password.mindy_pg_superuser.result

  clients = ["memos", "kitchen-owl", "score", "donetick"]
}

module "memo" {
  source = "../../modules/services/memo"

  providers = {
    docker     = docker.mindy
    postgresql = postgresql.mindy
  }

  host       = local.hosts.memo
  db_network = module.mindy_postgres.network_names["memos"]

  depends_on = [module.mindy_postgres]

  tailscale_ip = var.mindy_addr
  host_port    = local.mindy_ports.memos
}

module "donetick" {
  source = "../../modules/services/donetick"

  providers = {
    docker     = docker.mindy
    postgresql = postgresql.mindy
  }

  hosts = local.hosts.tasks
  oidc = {
    client_id     = zitadel_application_oidc.donetick.client_id
    auth_url      = "${local.issuer}/oauth/v2/authorize"
    token_url     = "${local.issuer}/oauth/v2/token"
    user_info_url = "${local.issuer}/oidc/v1/userinfo"
  }

  db_network = module.mindy_postgres.network_names["donetick"]

  depends_on = [module.mindy_postgres]
}

module "file_browser" {
  source = "../../modules/services/file-browser"

  providers = {
    docker = docker.mindy
  }

  host = local.hosts.drive
  oidc = {
    issuer_url = local.issuer
    client_id  = zitadel_application_oidc.drive.client_id
  }

  shares = [
    { dir = "gezin-officieel", name = "Gezin officieel", default_enabled = true, read_only = false, source = "/mnt/rafiki/documents/gezin-officieel" },
    { dir = "gezin-officieel-archive", name = "Gezin officieel archive", default_enabled = true, read_only = false, source = "/mnt/rafiki/documents/gezin-officieel-archive" },
    { dir = "audio", name = "Audio", default_enabled = true, read_only = false, source = "/mnt/rafiki/audio" },
    { dir = "audio-archive", name = "Audio archive", default_enabled = true, read_only = false, source = "/mnt/samson/audio-archive" },
    { dir = "wim", name = "Wim privé", default_enabled = false, read_only = false, source = "/mnt/rafiki/documents/wim" },
    { dir = "sara", name = "Sara prive", default_enabled = false, read_only = false, source = "/mnt/rafiki/documents/sara" },
    { dir = "media", name = "Media", default_enabled = false, read_only = true, source = "/mnt/samson/media" },
  ]
  data_path = "/docker-volumes/filebrowser/config"

  # The filebrowser account in nix/hosts/mindy/default.nix; the image's 1000 is
  # wim on mindy. users (100) opens the shares to it.
  host_account = {
    user   = "950:950"
    groups = ["100"]
  }

  tailscale_ip = var.mindy_addr
  host_port    = local.mindy_ports.filebrowser
}

module "homepage" {
  source = "../../modules/services/homepage"

  providers = {
    docker = docker.mindy
  }

  host       = local.hosts.homepage
  config_dir = "${path.module}/homepage"

  tailscale_ip = var.mindy_addr
  host_port    = local.mindy_ports.homepage
}

module "score" {
  source = "../../modules/services/score"

  providers = {
    docker     = docker.mindy
    postgresql = postgresql.mindy
  }

  hosts = {
    web = local.hosts.score
    api = local.hosts.score_api
  }
  oidc = {
    discovery_endpoint = "${local.issuer}/.well-known/openid-configuration"
    healthz_endpoint   = "${local.issuer}/auth/v1/healthz"
    introspection_url  = "${local.issuer}/oauth/v2/introspect"
    user_info_url      = "${local.issuer}/oidc/v1/userinfo"
    web_client_id      = zitadel_application_oidc.score_web.client_id
    native_client_id   = zitadel_application_oidc.score_native.client_id
    api_client_id      = zitadel_application_api.score_api.client_id
    project_id         = zitadel_project.score.id
  }
  api_client_secret = zitadel_application_api.score_api.client_secret

  db_network = module.mindy_postgres.network_names["score"]

  depends_on = [module.mindy_postgres]

  tailscale_ip  = var.mindy_addr
  api_host_port = local.mindy_ports.score_api
  web_host_port = local.mindy_ports.score_web
}

module "kitchen_owl" {
  source = "../../modules/services/kitchen-owl"

  providers = {
    docker     = docker.mindy
    postgresql = postgresql.mindy
  }

  host = local.hosts.keuken
  oidc = {
    issuer_url    = local.issuer
    client_id     = zitadel_application_oidc.kitchen_owl.client_id
    client_secret = zitadel_application_oidc.kitchen_owl.client_secret
  }

  db_network = module.mindy_postgres.network_names["kitchen-owl"]
  data_path  = "/docker-volumes/kitchen-owl/data"

  depends_on = [module.mindy_postgres]
}

module "wishlist" {
  source = "../../modules/services/wishlist"

  providers = {
    docker = docker.mindy
  }

  host = local.hosts.wishlist
  oidc = {
    issuer_url    = local.issuer
    client_id     = zitadel_application_oidc.wishlist.client_id
    client_secret = zitadel_application_oidc.wishlist.client_secret
  }

  data_path = "/docker-volumes/wishlist"
}

# immich's own cluster's superuser, on mindy:5434. Its container re-applies it
# on every start. Imported on 2026-12-11 from what used to be an input,
# TF_VAR_immich_pg_superuser_password, and kept: the import recorded that
# value's own length and characters, and without ignore_changes the
# difference with the two below would generate a new one.
resource "random_password" "immich_pg_superuser" {
  length  = 32
  special = false

  lifecycle {
    ignore_changes = [length, special]
  }
}

module "immich" {
  source = "../../modules/services/immich"

  providers = {
    docker     = docker.mindy
    postgresql = postgresql.immich
  }

  host = local.hosts.photos

  superuser_password = random_password.immich_pg_superuser.result

  tailscale_ip = var.mindy_addr
  host_port    = local.mindy_ports.immich
  db_host_port = local.mindy_ports.immich_postgres
}


module "backrest_mindy" {
  source = "../../modules/services/backrest"

  providers = {
    docker = docker.mindy
  }

  instance     = "mindy"
  tailscale_ip = var.mindy_addr

  # audio-archive, backups and media live on samson and are backed up there
  backup = [
    module.immich.backup,
    module.file_browser.backup,
    module.kitchen_owl.backup,
    module.wishlist.backup,
  ]

  repository_password = random_password.backrest_repository.result

  # backup everything to both snow-white and samson
  storage_box = {
    id   = module.hetzner.storage_box_id
    host = module.hetzner.storage_box_host
  }
  rest_server = {
    name = "samson"
    url  = "http://${var.samson_addr}:${local.samson_ports.rest_server}"
  }

  port = local.mindy_ports.backrest
}

# --- inputs ---------------------------------------------------------------

variable "mindy_addr" {
  type        = string
  description = "mindy's TAILNET address."
}

# --- outputs --------------------------------------------------------------

output "score_frontend_config" {
  description = "The FRONTEND_PROD_CONFIG variable of the score repository, which ../github sets from it."
  sensitive   = true
  value       = module.score.frontend_config
}

output "filebrowser_admin_password" {
  value     = module.file_browser.admin_password
  sensitive = true
}

output "mindy_pg_superuser_password" {
  description = "For databasus on samson, and pg-major-upgrade.sh."
  value       = random_password.mindy_pg_superuser.result
  sensitive   = true
}


output "backrest_mindy_password" {
  value     = module.backrest_mindy.ui_password
  sensitive = true
}

output "traefik_mindy_password" {
  value     = module.mindy_traefik.dashboard_password
  sensitive = true
}
