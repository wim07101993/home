# The secrets and variables of the app repositories' GitHub Actions: Google Play
# service accounts and their keys, made here; values ../production makes, read
# from its state; and values that only live in the vault, copied. Its own root,
# its own state: the daily apply of ../production never needs a Google or a
# GitHub credential for something that changes a few times a year. See
# ./readme.md for the steps to apply it.

terraform {
  required_version = ">= 1.11.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.12"
    }
    github = {
      source  = "integrations/github"
      version = "~> 6.13"
    }
  }

  # Same passphrase and same backend database as production, different schema.
  # State holds the service accounts' private keys.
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

    # ../production's state, read below: encrypted with the same passphrase.
    remote_state_data_sources {
      default {
        method = method.aes_gcm.main
      }
    }
  }

  backend "pg" {
    schema_name = "tofu_github"
  }
}

# The Google Cloud project everything Google Play is in ("Google Play Console
# Developer", which the Play Console made), shared with the apps outside this
# root. Tofu adds to it and does not own it: see ./readme.md, "Once".
locals {
  google_project = "pc-api-4874872537288450742-653"
}

# The API every app's service account calls, enabled in the project their calls
# are counted against. Left on when this is destroyed, for the apps outside this
# root that share the project.
resource "google_project_service" "android_publisher" {
  service            = "androidpublisher.googleapis.com"
  disable_on_destroy = false
}

# Signed in as tofu-google-play, a service account whose key env.sh exports as
# GOOGLE_CREDENTIALS, from the vault; or, without it, as you, through gcloud's
# application default credentials. See ./readme.md, "Once".
#
# Calls made with your own credentials are counted against a quota project,
# which some APIs (Service Usage, to switch the Publisher API on) insist on.
# Named here, it is the same project, and gcloud's credentials need no
# `set-quota-project` of their own. The service account's calls count against
# it anyway: it lives there.
provider "google" {
  project               = local.google_project
  billing_project       = local.google_project
  user_project_override = true
}

# ../production's outputs, for the values it makes that a repository needs.
# Same database, so the same PG_CONN_STR.
data "terraform_remote_state" "production" {
  backend = "pg"
  config = {
    schema_name = "tofu_infra"
  }
}

# The token is read from GITHUB_TOKEN, which env.sh sets.
provider "github" {
  owner = "wim07101993"
}
