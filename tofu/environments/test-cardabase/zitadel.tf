# cardabase in production's Zitadel, in the org ../production/zitadel.tf makes
# for this environment: the project the backend takes tokens for, the app's
# client, and a user to sign in with.

# Everyone who can sign in shares the same cards, so only users granted the
# project can.
resource "zitadel_project" "cardabase" {
  name   = "cardabase"
  org_id = var.zitadel_org_id

  project_role_check = true
}

resource "zitadel_project_role" "user" {
  org_id       = var.zitadel_org_id
  project_id   = zitadel_project.cardabase.id
  role_key     = "user"
  display_name = "user"
}

# The app signs in in the phone's browser, with PKCE and no secret, and keeps
# syncing with refresh tokens. A JWT access token, so the backend checks it
# against the issuer's keys instead of introspecting every request; its
# audience holds the project's id.
resource "zitadel_application_oidc" "app" {
  org_id     = var.zitadel_org_id
  project_id = zitadel_project.cardabase.id
  name       = "cardabase-app"

  redirect_uris = [
    "com.georgeyt9769.cardabase:/oauth2redirect",
    "com.georgeyt9769.cardabase.debug:/oauth2redirect",
  ]
  response_types    = ["OIDC_RESPONSE_TYPE_CODE"]
  grant_types       = ["OIDC_GRANT_TYPE_AUTHORIZATION_CODE", "OIDC_GRANT_TYPE_REFRESH_TOKEN"]
  app_type          = "OIDC_APP_TYPE_NATIVE"
  auth_method_type  = "OIDC_AUTH_METHOD_TYPE_NONE"
  access_token_type = "OIDC_TOKEN_TYPE_JWT"
}

# Zitadel's default password policy wants all four kinds of character.
resource "random_password" "test_user" {
  length           = 24
  min_upper        = 1
  min_lower        = 1
  min_numeric      = 1
  min_special      = 1
  override_special = "!#%*-_=+"
}

resource "zitadel_human_user" "test" {
  org_id     = var.zitadel_org_id
  user_name  = "test"
  first_name = "Test"
  last_name  = "User"

  # Verified, and with a password, so Zitadel mails nobody.
  email             = "test@${local.domain}"
  is_email_verified = true

  initial_password             = random_password.test_user.result
  initial_skip_password_change = true
}

resource "zitadel_user_grant" "test" {
  org_id     = var.zitadel_org_id
  project_id = zitadel_project.cardabase.id
  user_id    = zitadel_human_user.test.id
  role_keys  = [zitadel_project_role.user.role_key]
}
