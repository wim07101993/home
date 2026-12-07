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
  dashboard_host = "traefik.wvl.app"

  routing = [
    module.file_browser.traefik,
    module.immich.traefik,
    module.homepage.traefik,
    module.it_tools.traefik,
    module.kitchen_owl.traefik,
    module.memo.traefik,
    module.donetick.traefik,
    module.score.traefik,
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
    zitadel    = zitadel
  }

  db_network = module.mindy_postgres.network_names["memos"]

  zitadel_org_id = module.zitadel.org_home_id

  depends_on = [module.mindy_postgres]

  tailscale_ip = var.mindy_addr
  host_port    = local.mindy_ports.memos
}

module "donetick" {
  source = "../../modules/services/donetick"

  providers = {
    docker     = docker.mindy
    postgresql = postgresql.mindy
    zitadel    = zitadel
  }

  db_network = module.mindy_postgres.network_names["donetick"]

  zitadel_org_id = module.zitadel.org_home_id

  depends_on = [module.mindy_postgres]
}

module "file_browser" {
  source = "../../modules/services/file-browser"

  providers = {
    docker  = docker.mindy
    zitadel = zitadel
  }

  zitadel_org_id = module.zitadel.org_home_id

  tailscale_ip = var.mindy_addr
  host_port    = local.mindy_ports.filebrowser
}

module "homepage" {
  source = "../../modules/services/homepage"

  providers = {
    docker = docker.mindy
  }

  tailscale_ip = var.mindy_addr
  host_port    = local.mindy_ports.homepage
}

module "score" {
  source = "../../modules/services/score"

  providers = {
    docker     = docker.mindy
    postgresql = postgresql.mindy
    zitadel    = zitadel
  }

  db_network = module.mindy_postgres.network_names["score"]

  zitadel_org_id = module.zitadel.org_home_id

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
    zitadel    = zitadel
  }

  db_network = module.mindy_postgres.network_names["kitchen-owl"]

  zitadel_org_id = module.zitadel.org_home_id

  depends_on = [module.mindy_postgres]
}

module "immich" {
  source = "../../modules/services/immich"

  providers = {
    docker     = docker.mindy
    zitadel    = zitadel
    postgresql = postgresql.immich
  }

  zitadel_org_id = module.zitadel.org_home_id

  superuser_password = var.immich_pg_superuser_password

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

variable "immich_pg_superuser_password" {
  type      = string
  sensitive = true
}

# --- outputs --------------------------------------------------------------

output "score_frontend_config" {
  description = "The FRONTEND_PROD_CONFIG variable of the score repository. `tofu output -raw score_frontend_config | gh variable set FRONTEND_PROD_CONFIG -R wim07101993/score`."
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
