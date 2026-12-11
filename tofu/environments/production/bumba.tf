locals {
  bumba_ports = {
    traefik_http      = 80
    traefik_https     = 443
    storage_box_proxy = 2223
    smtp_relay        = 2525
    zitadel           = 3001
    zitadel_login     = 3002
    gatus             = 3009
    postgres          = 5432
  }
}

check "bumba_unique_ports" {
  assert {
    condition     = length(values(local.bumba_ports)) == length(distinct(values(local.bumba_ports)))
    error_message = "two services in bumba.tf are published on the same host port"
  }
}

module "smtp_relay_bumba" {
  source = "../../modules/services/smtp-relay"

  providers = {
    docker = docker.bumba
  }

  login     = "bumba"
  host_port = local.bumba_ports.smtp_relay
}

module "reverse_proxy_bumba" {
  source = "../../modules/services/reverse-proxy"

  providers = {
    docker = docker.bumba
  }

  host           = "bumba"
  container_name = "reverse-proxy"
  dashboard_host = local.hosts.traefik_bumba

  routing = [
    module.zitadel_server.traefik,
    module.gatus.traefik,
    module.ntfy.traefik,

    # Every site of mindy's, forwarded to its internal traefik.
    module.mindy_traefik.traefik,

    # music.wvl.app. navidrome runs on samson; this route is the only way in
    # from the internet. Its rule is longer than feishin's, so it wins for
    # navidrome's paths, and feishin takes the rest.
    module.navidrome.traefik,
    module.feishin_bumba.traefik,
  ]

  # The test environments in ../test-*, each with a traefik of its own on plop
  # that gets the certificates for its names itself. Each takes one name under
  # test.wvl.app and its subdomains.
  tls_passthrough = {
    test-nextgen = {
      host_regexp = "^(.+\\.)?nextgen\\.test\\.wvl\\.app$"
      address     = "${var.plop_addr}:${local.plop_ports.test_nextgen_traefik}"
    }
    test-cardabase = {
      host_regexp = "^(.+\\.)?cardabase\\.test\\.wvl\\.app$"
      address     = "${var.plop_addr}:${local.plop_ports.test_cardabase_traefik}"
    }
  }

  http_port  = local.bumba_ports.traefik_http
  https_port = local.bumba_ports.traefik_https
}

# Named for its host so that moving it here from mindy destroys the old one:
# a module whose provider changes would leave its container behind on mindy.
module "feishin_bumba" {
  source = "../../modules/services/feishin"

  providers = {
    docker = docker.bumba
  }

  host = local.hosts.music
}

module "zitadel_server" {
  source = "../../modules/services/zitadel"

  providers = {
    docker     = docker.bumba
    postgresql = postgresql.bumba
  }

  host       = local.hosts.auth
  db_network = module.postgres_bumba.network_names["zitadel"]

  depends_on = [module.postgres_bumba]

  # published on the host
  tailscale_ip    = var.bumba_addr
  host_port       = local.bumba_ports.zitadel
  login_host_port = local.bumba_ports.zitadel_login
}

module "postgres_bumba" {
  source = "../../modules/services/postgres"

  providers = {
    docker = docker.bumba
  }

  host_ip   = var.bumba_addr
  host_port = local.bumba_ports.postgres

  clients = ["zitadel"]
}

module "storage_box_proxy" {
  source = "../../modules/services/storage-box-proxy"

  providers = {
    docker = docker.bumba
  }

  target_host  = module.hetzner.storage_box_host
  tailscale_ip = var.bumba_addr

  listen_port = local.bumba_ports.storage_box_proxy
}

module "gatus" {
  source = "../../modules/services/gatus"

  providers = {
    docker = docker.bumba
  }

  host   = local.hosts.status
  config = file("${path.module}/gatus.yaml")
  oidc = {
    client_id     = zitadel_application_oidc.gatus.client_id
    client_secret = zitadel_application_oidc.gatus.client_secret
  }

  smtp = {
    username = "${mailgun_domain_credential.gatus_smtp.login}@${mailgun_domain_credential.gatus_smtp.domain}"
    password = random_password.gatus_smtp.result
  }
  ntfy       = module.ntfy.gatus
  ntfy_token = module.ntfy.gatus_token

  data_path    = "/docker-volumes/gatus/data"
  tailscale_ip = var.bumba_addr
  host_port    = local.bumba_ports.gatus
}

# gatus's mail account for its email alerts. The sender, recipient and SMTP
# host are in gatus.yaml; the username is derived from this credential, so the
# two cannot disagree -- the symptom of that would be a silent SMTP auth
# failure: alerts generated, never delivered.
resource "random_password" "gatus_smtp" {
  length = 32

  # Mailgun's SMTP password goes through SASL PLAIN and ends up interpolated
  # into gatus.yaml. Alphanumeric avoids a class of quoting bugs for no real
  # loss of entropy at this length.
  special = false
}

resource "mailgun_domain_credential" "gatus_smtp" {
  domain   = "mail.wvl.app"
  login    = "gatus"
  password = random_password.gatus_smtp.result
  region   = "eu" # must match the SMTP host in gatus.yaml
}

module "ntfy" {
  source = "../../modules/services/ntfy"

  providers = {
    docker = docker.bumba
  }

  host = local.hosts.ntfy
}

# --- inputs ---------------------------------------------------------------

variable "bumba_addr" {
  type        = string
  description = "bumba's TAILNET address. Never the public IP: postgres runs sslmode=disable and relies on WireGuard for transport security."
}

variable "bumba_pg_superuser_password" {
  type        = string
  sensitive   = true
  description = "postgres superuser password, from /docker-volumes/db/db_password.txt on bumba."
}

# --- outputs --------------------------------------------------------------

output "ntfy_password" {
  description = "The phone app's login on https://ntfy.wvl.app, user wim. `tofu output -raw ntfy_password`."
  value       = module.ntfy.wim_password
  sensitive   = true
}

output "donetick_webhook_url" {
  description = "Donetick's circle webhook (Settings -> Webhook): ntfy's tasks topic, with its token. `tofu output -raw donetick_webhook_url`."
  value       = module.ntfy.donetick_webhook_url
  sensitive   = true
}

output "samson_ntfy_token" {
  description = "samson's publisher token for ntfy's alerts topic, read by its smartd. Not in the repo: `tofu output -raw samson_ntfy_token | ssh wim@100.71.248.106 'sudo install -D -m 0600 /dev/stdin /etc/ntfy/token'`."
  value       = module.ntfy.samson_token
  sensitive   = true
}

output "forgejo_ntfy_token" {
  description = "Publisher token for ntfy's alerts topic, used by .forgejo/workflows/tofu-apply.yml. A Forgejo secret, NTFY_TOKEN: `tofu output -raw forgejo_ntfy_token`."
  value       = module.ntfy.forgejo_token
  sensitive   = true
}

output "traefik_bumba_password" {
  value     = module.reverse_proxy_bumba.dashboard_password
  sensitive = true
}


