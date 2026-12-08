# Zitadel nextgen on plop, under *.nextgen.test.wvl.app, to test whether what
# production runs on Zitadel v4 still works on it. Its own root, its own state:
# nothing here is part of a production plan, and `tofu destroy` here touches
# nothing outside this directory. See ./readme.md for the steps to apply it.

terraform {
  required_version = ">= 1.11.0"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 4.0"
    }
    # Version 4, from the provider's nextgen branch. It is not on the registry
    # yet, so it is built locally and loaded through dev_overrides. Without a
    # constraint, `tofu init` installs the registry's v3 and the override
    # replaces it at plan time. Without the override, v3 rejects every block
    # here instead of quietly managing something else.
    # Version 4 is a local build (see readme.md), loaded through dev_overrides
    # in TF_CLI_CONFIG_FILE. init still fetches v3 from the registry, and
    # without the override tofu runs that one: it asks for
    # provider.zitadel.domain.
    zitadel = {
      source = "zitadel/zitadel"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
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
    schema_name = "tofu_test_nextgen"
  }
}

provider "docker" {
  host = "ssh://wim@${var.plop_addr}"
}

# The test postgres (./plop.tf), for the databases of nextgen and the apps.
provider "postgresql" {
  host     = var.plop_addr
  port     = local.db_port
  database = "postgres"
  username = "postgres"
  password = random_password.pg_superuser.result
  sslmode  = "disable"

  max_connections = 4
}

# Creates the Home project. With no token, the project it creates is managed
# with that project's own secret, and nothing else can be done with it.
provider "zitadel" {
  url = "https://${local.hosts.server}"
}

# Everything inside the Home project, authenticated with its secret.
provider "zitadel" {
  alias      = "home"
  url        = "https://${local.hosts.server}"
  token      = zitadel_project.home.project_secret
  project_id = zitadel_project.home.id
}
