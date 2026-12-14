# QR code generator (github.com/wim07101993/qr_code_generator).

# --- Google Play ------------------------------------------------------------
#
# Its release workflow, .github/workflows/release-google-play.yml, uploads
# every tagged release to production with r0adkll/upload-google-play, signed in
# with the key below.
#
# The account was made by hand in 2023, as "fastlane", and is adopted here
# rather than made anew: its grant in the Play Console is tied to its email,
# which also means account_id cannot change without losing that grant.
import {
  to = google_service_account.qr_code_generator
  id = "projects/${local.google_project}/serviceAccounts/fastlane@${local.google_project}.iam.gserviceaccount.com"
}

resource "google_service_account" "qr_code_generator" {
  account_id   = "fastlane"
  display_name = "QR code generator: Google Play releases"
  description  = "Uploads QR code generator's releases to Google Play, from github.com/wim07101993/qr_code_generator's release-google-play.yml."
}

# A new key, not the one from 2023: a key's private half is only handed out
# when it is made, so that one cannot be adopted. It stays valid until it is
# deleted by hand (./readme.md, "QR code generator").
#
# Rotate it with:   tofu apply -replace=google_service_account_key.qr_code_generator
# The secret below follows in the same apply.
resource "google_service_account_key" "qr_code_generator" {
  service_account_id = google_service_account.qr_code_generator.name
}

# The JSON key, as release-google-play.yml reads it, in place of the one set by
# hand in 2023.
resource "github_actions_secret" "qr_code_generator_play_store_config" {
  repository  = "qr_code_generator"
  secret_name = "PLAY_STORE_CONFIG_JSON"
  value       = base64decode(google_service_account_key.qr_code_generator.private_key)
}

# --- signing ----------------------------------------------------------------
#
# The upload key build-android.yml signs the APK and the app bundle with: the
# key Google Play knows uploads as the QR code generator's, so it is copied, never made anew.
# The vault holds it (var.qr_code_generator_upload_key).
locals {
  qr_code_generator_upload_key_secrets = {
    PLAY_STORE_UPLOAD_KEY = var.qr_code_generator_upload_key.keystore
    KEYSTORE_PASSWORD     = var.qr_code_generator_upload_key.store_password
    KEYSTORE_KEY_ALIAS    = var.qr_code_generator_upload_key.key_alias
    KEYSTORE_KEY_PASSWORD = var.qr_code_generator_upload_key.key_password
  }
}

resource "github_actions_secret" "qr_code_generator_upload_key" {
  for_each    = toset(keys(local.qr_code_generator_upload_key_secrets))
  repository  = "qr_code_generator"
  secret_name = each.key
  value       = local.qr_code_generator_upload_key_secrets[each.key]
}
