# The cardabase backend on plop, under *.cardabase.test.wvl.app, signing in
# against production's Zitadel and keeping its cards in production's postgres
# on plop. Its own root, its own state: nothing here is part of a production
# plan. See ./readme.md for the steps to apply it.

terraform {
  required_version = ">= 1.11.0"

  required_providers {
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
    postgresql = {
      source  = "cyrilgdn/postgresql"
      version = "~> 1.25"
    }
  }

  # Same passphrase and same backend database as production, different schema.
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

    plan {
      method = method.aes_gcm.main
    }
  }

  backend "pg" {
    schema_name = "tofu_test_cardabase"
  }
}

provider "docker" {
  host = "ssh://wim@${var.plop_addr}"
}

# Production's postgres on plop, banki's (../production/plop.tf), for this
# environment's database and role.
provider "postgresql" {
  host     = var.plop_addr
  port     = 5432
  database = "postgres"
  username = "postgres"
  password = var.plop_pg_superuser_password
  sslmode  = "disable"

  max_connections = 4
}

# Production's Zitadel, as the owner of this environment's org and of nothing
# else (../production/zitadel.tf).
provider "zitadel" {
  domain           = local.zitadel_domain
  port             = "443"
  jwt_profile_json = var.zitadel_key
}
