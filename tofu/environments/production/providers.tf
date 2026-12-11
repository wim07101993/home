terraform {
  required_version = ">= 1.11.0"

  required_providers {
    hcloud = {
      source  = "hetznercloud/hcloud"
      version = "~> 1.70"
    }
    postgresql = {
      source  = "cyrilgdn/postgresql"
      version = "~> 1.25"
    }
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.0"
    }
    zitadel = {
      source  = "zitadel/zitadel"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    mailgun = {
      source  = "wgebis/mailgun"
      version = "~> 0.10"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
    http = {
      source  = "hashicorp/http"
      version = "~> 3.6"
    }
    adguard = {
      source  = "gmichels/adguard"
      version = "~> 1.7"
    }
  }

  # State holds the Storage Box password in cleartext, plus every database
  # password this module grows. Three mechanisms keep that safe, and they are
  # not alternatives to each other:
  #
  #   .gitignore   keeps state out of this (public) repo
  #   pg backend   keeps it off the internet -- bumba only, over Tailscale
  #   encryption   makes it useless to whoever gets a copy anyway
  #
  # The third is what covers the copies nobody decides about: the row lands on
  # bumba's Hetzner volume, again in the pg_dump to samson, and again on the
  # 14 TB drive at the family. Every one of those is ciphertext.
  encryption {
    key_provider "pbkdf2" "main" {
      passphrase = var.state_passphrase
    }

    method "aes_gcm" "main" {
      keys = key_provider.pbkdf2.main
    }

    state {
      method = method.aes_gcm.main
    }

    # Plan files carry the same secrets as state. `tofu plan -out=` without
    # this writes them to disk in the clear.
    plan {
      method = method.aes_gcm.main
    }
  }

  backend "pg" {
    schema_name = "tofu_infra"
  }
}

# --- providers ----------------------------------------------------------

provider "hcloud" {
}

provider "postgresql" {
  alias    = "bumba"
  host     = var.bumba_addr
  port     = local.bumba_ports.postgres
  database = "postgres"
  username = "postgres"
  password = var.bumba_pg_superuser_password
  sslmode  = "disable"

  max_connections = 4
}

# mindy's postgres. Aliased; bumba's is the default provider above. score's
# database and role live here after the 2026-09-17 move.
provider "postgresql" {
  alias    = "mindy"
  host     = var.mindy_addr
  port     = local.mindy_ports.postgres
  database = "postgres"
  username = "postgres"
  password = random_password.mindy_pg_superuser.result
  sslmode  = "disable"

  max_connections = 4
}

# plop's postgres, banki's.
provider "postgresql" {
  alias    = "plop"
  host     = var.plop_addr
  port     = local.plop_ports.postgres
  database = "postgres"
  username = "postgres"
  password = random_password.plop_pg_superuser.result
  sslmode  = "disable"

  max_connections = 4
}

provider "postgresql" {
  alias    = "immich"
  host     = var.mindy_addr
  port     = local.mindy_ports.immich_postgres
  database = "postgres"
  username = "postgres"
  password = random_password.immich_pg_superuser.result
  sslmode  = "disable"

  max_connections = 4
}

provider "docker" {
  alias = "bumba"
  host  = "ssh://wim@${var.bumba_addr}"
}

provider "docker" {
  alias = "mindy"
  host  = "ssh://wim@${var.mindy_addr}"
}

provider "docker" {
  alias = "samson"
  host  = "ssh://wim@${var.samson_addr}"
}

provider "docker" {
  alias = "plop"
  host  = "ssh://wim@${var.plop_addr}"
}

provider "zitadel" {
  domain = local.hosts.auth
  port   = "443"

  system_api {
    user = module.zitadel_server.system_api_user
    key  = module.zitadel_server.system_api_private_key
  }
}

provider "mailgun" {
  api_key = var.mailgun_api_key
}

provider "adguard" {
  host     = "${var.plop_addr}:${local.plop_ports.adguard_home}"
  scheme   = "http"
  username = "wim"
  password = module.adguard_home.admin_password
}

provider "adguard" {
  alias    = "samson"
  host     = "${var.samson_addr}:${local.samson_ports.adguard_home}"
  scheme   = "http"
  username = "wim"
  password = module.adguard_home_samson.admin_password
}

# --- inputs ---------------------------------------------------------------

# Read by the `encryption` block, which OpenTofu evaluates before the resource
# graph exists -- hence an environment variable and not a tfvars file.
variable "state_passphrase" {
  type        = string
  sensitive   = true
  description = "State encryption passphrase, 16+ chars. TF_VAR_state_passphrase."
}
