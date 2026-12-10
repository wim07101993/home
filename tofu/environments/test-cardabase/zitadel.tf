# cardabase in production's Zitadel, in the org ../production/zitadel.tf makes
# for this environment: the project the backend takes tokens for, and the
# app's client.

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

# The app signs in in the phone's or the desktop's browser, with PKCE and no secret, and keeps
# syncing with refresh tokens. A JWT access token, so the backend checks it
# against the issuer's keys instead of introspecting every request; its
# audience holds the project's id.
resource "zitadel_application_oidc" "app" {
  org_id     = var.zitadel_org_id
  project_id = zitadel_project.cardabase.id
  name       = "cardabase-app"

  # On Linux there is no custom scheme: the app listens on a loopback port of
  # its own choosing. Zitadel matches a native client's loopback redirects on
  # their path only, so this one takes any port, on localhost or 127.0.0.1.
  redirect_uris = [
    "com.georgeyt9769.cardabase:/oauth2redirect",
    "com.georgeyt9769.cardabase.debug:/oauth2redirect",
    "cardabase:/oauth2redirect",
    "http://localhost/oauth2redirect",
  ]
  response_types    = ["OIDC_RESPONSE_TYPE_CODE"]
  grant_types       = ["OIDC_GRANT_TYPE_AUTHORIZATION_CODE", "OIDC_GRANT_TYPE_REFRESH_TOKEN"]
  app_type          = "OIDC_APP_TYPE_NATIVE"
  auth_method_type  = "OIDC_AUTH_METHOD_TYPE_NONE"
  access_token_type = "OIDC_TOKEN_TYPE_JWT"
}
