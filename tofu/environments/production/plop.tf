# matterjs-server publishes nothing.
locals {
  plop_ports = {
    home_assistant            = 8123
    home_assistant_coiot_port = 5683
    adguard_home              = 3000
    adguard_home_dns          = 53
    smtp_relay                = 2525
    backrest                  = 9898
    forgejo                   = 3001
    arcane                    = 3552
    postgres                  = 5432
    banki                     = 8080
    # The test environments in ../test-*, each a root of its own: reserved
    # here.
    test_nextgen_traefik   = 8443
    test_nextgen_postgres  = 5433
    test_cardabase_traefik = 8444
  }
}

check "plop_unique_ports" {
  assert {
    condition     = length(values(local.plop_ports)) == length(distinct(values(local.plop_ports)))
    error_message = "two services in plop.tf are published on the same host port"
  }
}

module "smtp_relay_plop" {
  source = "../../modules/services/smtp-relay"

  providers = {
    docker = docker.plop
  }

  login     = "plop"
  host_port = local.plop_ports.smtp_relay
}

module "home_assistant" {
  source = "../../modules/services/home-assistant"

  providers = {
    docker = docker.plop
  }

  oidc = {
    discovery_url = "${local.issuer}/.well-known/openid-configuration"
    client_id     = zitadel_application_oidc.home_assistant.client_id
    client_secret = zitadel_application_oidc.home_assistant.client_secret
  }
  tailscale_ip = var.plop_addr

  host_port  = local.plop_ports.home_assistant
  coiot_port = local.plop_ports.home_assistant_coiot_port
}

module "adguard_home" {
  source = "../../modules/services/adguard-home"

  providers = {
    docker  = docker.plop
    adguard = adguard
  }

  image_tag   = local.adguard_version_this_apply.plop
  router_addr = local.adguard.router_addr
  dns_records = local.adguard.dns_records

  host_port = local.plop_ports.adguard_home
  dns_port  = local.plop_ports.adguard_home_dns
}

module "forgejo" {
  source = "../../modules/services/forgejo"

  providers = {
    docker = docker.plop
  }

  tailscale_ip = var.plop_addr
  host_port    = local.plop_ports.forgejo
}

# Compose stacks for testing, managed from a browser.
module "arcane" {
  source = "../../modules/services/arcane"

  providers = {
    docker = docker.plop
  }

  oidc = {
    issuer_url    = local.issuer
    client_id     = zitadel_application_oidc.arcane.client_id
    client_secret = zitadel_application_oidc.arcane.client_secret
  }
  tailscale_ip = var.plop_addr
  host_port    = local.plop_ports.arcane
}

resource "random_password" "plop_pg_superuser" {
  length  = 32
  special = false
}

# Its own, so bank transactions stay in the house. Only on the tailnet: for
# tofu's postgresql.plop provider and samson's databasus. ../test-cardabase
# keeps its database here too, and creates it itself; this root only gives it
# a network to the cluster.
module "plop_postgres" {
  source = "../../modules/services/postgres"

  providers = {
    docker = docker.plop
  }

  host_port          = local.plop_ports.postgres
  host_ip            = var.plop_addr
  superuser_password = random_password.plop_pg_superuser.result

  clients = ["banki", "test-cardabase"]
}

# Belfius exports into KitchenOwl's expenses.
module "banki" {
  source = "../../modules/services/banki"

  providers = {
    docker     = docker.plop
    postgresql = postgresql.plop
  }

  db_network = module.plop_postgres.network_names["banki"]

  tailscale_ip     = var.plop_addr
  host_port        = local.plop_ports.banki
  kitchenowl_url   = "https://${local.hosts.keuken}"
  kitchenowl_token = var.banki_kitchenowl_token

  depends_on = [module.plop_postgres]
}

module "backrest_plop" {
  source = "../../modules/services/backrest"

  providers = {
    docker = docker.plop
  }

  instance     = "plop"
  tailscale_ip = var.plop_addr

  backup = [
    module.home_assistant.backup,
    module.adguard_home.backup,
    module.forgejo.backup,
  ]

  repository_password = random_password.backrest_repository.result

  # backup everything to both snow-white and samson
  storage_box = {
    id   = module.hetzner.storage_box_id
    host = module.hetzner.storage_box_host

    # Through bumba, like samson: from home the Storage Box offers no way in.
    via = { host = var.bumba_addr, port = module.storage_box_proxy.listen_port }
  }
  rest_server = {
    name = "samson"
    url  = "http://${var.samson_addr}:${local.samson_ports.rest_server}"
  }

  port = local.plop_ports.backrest
}

# --- inputs ---------------------------------------------------------------

variable "plop_addr" {
  type        = string
  description = "plop's TAILNET address. Home Assistant, the Matter server and AdGuard Home's API; reached as wim over SSH for the docker provider."
}

variable "banki_kitchenowl_token" {
  type        = string
  sensitive   = true
  description = "A long-lived KitchenOwl token for banki, from keuken.wvl.app > Settings > Sessions. Expenses are created as its user."
}

# --- outputs --------------------------------------------------------------

output "adguard_home_password" {
  value     = module.adguard_home.admin_password
  sensitive = true
}

output "plop_pg_superuser_password" {
  description = "For databasus on samson."
  value       = random_password.plop_pg_superuser.result
  sensitive   = true
}

output "forgejo_admin_password" {
  value     = module.forgejo.admin_password
  sensitive = true
}

output "backrest_plop_password" {
  value     = module.backrest_plop.ui_password
  sensitive = true
}
