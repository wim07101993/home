# Score (github.com/wim07101993/score).

# --- Google Play ------------------------------------------------------------
#
# Its release workflow, .github/workflows/release-google-play.yml, uploads
# every tagged release and the store listing with fastlane, signed in with the
# key below.
#
# The account needs no role in Google Cloud. What it may do is granted in the
# Play Console, to its email (the output below), and only there: no API or
# provider manages Play Console users. See ./readme.md, "Apply".

resource "google_service_account" "score" {
  account_id   = "score-play-publisher"
  display_name = "Score: Google Play releases"
  description  = "Uploads Score's releases and store listing to Google Play, from github.com/wim07101993/score's release-google-play.yml."
}

# Rotate it with:   tofu apply -replace=google_service_account_key.score
# The secret below follows in the same apply.
resource "google_service_account_key" "score" {
  service_account_id = google_service_account.score.name
}

# The JSON key, as release-google-play.yml reads it. It never touches the disk:
# from the key straight into the secret, and nowhere else but this (encrypted)
# state.
resource "github_actions_secret" "score_play_store_config" {
  repository  = "score"
  secret_name = "PLAY_STORE_CONFIG_JSON"
  value       = base64decode(google_service_account_key.score.private_key)
}

# The address to invite in the Play Console.
#
#   tofu output -raw score_service_account
output "score_service_account" {
  value = google_service_account.score.email
}

# --- the app's config -------------------------------------------------------
#
# The config every build but a branch's is made with: the Zitadel apps' client
# ids and the hosts, all of them made in ../production (module.score there).
# Not a secret: it ships inside every build. Set by hand, with gh, before this
# root managed it.
import {
  to = github_actions_variable.score_frontend_config
  id = "score:FRONTEND_PROD_CONFIG"
}

resource "github_actions_variable" "score_frontend_config" {
  repository    = "score"
  variable_name = "FRONTEND_PROD_CONFIG"
  value         = nonsensitive(data.terraform_remote_state.production.outputs.score_frontend_config)
}

# --- signing ----------------------------------------------------------------
#
# The upload key build-android.yml signs the APK and the app bundle with: the
# key Google Play knows uploads as Score's, so it is copied, never made anew.
# The vault holds it (var.score_upload_key).
locals {
  score_upload_key_secrets = {
    PLAY_STORE_UPLOAD_KEY = var.score_upload_key.keystore
    KEYSTORE_PASSWORD     = var.score_upload_key.store_password
    KEYSTORE_KEY_ALIAS    = var.score_upload_key.key_alias
    KEYSTORE_KEY_PASSWORD = var.score_upload_key.key_password
  }
}

resource "github_actions_secret" "score_upload_key" {
  for_each    = toset(keys(local.score_upload_key_secrets))
  repository  = "score"
  secret_name = each.key
  value       = local.score_upload_key_secrets[each.key]
}
