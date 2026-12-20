# The projects and apps registered in production's Zitadel (./zitadel.tf),
# one section per project. The apps get their clients from here; each module
# only takes the client it is given.

# --- status -------------------------------------------------------------------
# gatus, at the status host.

resource "zitadel_project" "status" {
  name   = "status"
  org_id = zitadel_org.home.id

  project_role_assertion = true
  project_role_check     = true
  has_project_check      = true
}

resource "zitadel_project_role" "status_admin" {
  org_id       = zitadel_org.home.id
  project_id   = zitadel_project.status.id
  role_key     = "admin"
  display_name = "admin"
  group        = "admin"
}

resource "zitadel_application_oidc" "gatus" {
  org_id     = zitadel_org.home.id
  project_id = zitadel_project.status.id
  name       = "gatus"

  redirect_uris    = ["https://${local.hosts.status}/authorization-code/callback"]
  response_types   = ["OIDC_RESPONSE_TYPE_CODE"]
  grant_types      = ["OIDC_GRANT_TYPE_AUTHORIZATION_CODE", "OIDC_GRANT_TYPE_REFRESH_TOKEN"]
  app_type         = "OIDC_APP_TYPE_WEB"
  auth_method_type = "OIDC_AUTH_METHOD_TYPE_BASIC"
}

# --- tasks --------------------------------------------------------------------
# donetick, at the tasks hosts.

resource "zitadel_project" "tasks" {
  name   = "tasks"
  org_id = zitadel_org.home.id

  project_role_assertion = true
  project_role_check     = true
  has_project_check      = true
}

resource "zitadel_project_role" "tasks_family" {
  org_id       = zitadel_org.home.id
  project_id   = zitadel_project.tasks.id
  role_key     = "family"
  display_name = "family"
  group        = "family"
}

resource "zitadel_application_oidc" "donetick" {
  org_id     = zitadel_org.home.id
  project_id = zitadel_project.tasks.id
  name       = "donetick"

  redirect_uris = concat(
    [for h in local.hosts.tasks : "https://${h}/auth/oauth2"],
    ["donetick://auth/oauth2"],
  )
  post_logout_redirect_uris = [for h in local.hosts.tasks : "https://${h}"]
  response_types            = ["OIDC_RESPONSE_TYPE_CODE"]
  grant_types               = ["OIDC_GRANT_TYPE_AUTHORIZATION_CODE"]

  app_type         = "OIDC_APP_TYPE_NATIVE"
  auth_method_type = "OIDC_AUTH_METHOD_TYPE_NONE"
}

# --- score --------------------------------------------------------------------
# score: the web app at the first score host, the native apps, and the API.

resource "zitadel_project" "score" {
  name   = "Score"
  org_id = zitadel_org.home.id

  project_role_assertion = true
  project_role_check     = true
  has_project_check      = true
}

resource "zitadel_project_role" "score_editor" {
  org_id       = zitadel_org.home.id
  project_id   = zitadel_project.score.id
  role_key     = "score_editor"
  display_name = "Score editor"
}

resource "zitadel_project_role" "score_viewer" {
  org_id       = zitadel_org.home.id
  project_id   = zitadel_project.score.id
  role_key     = "score_viewer"
  display_name = "score viewer"
}

resource "zitadel_application_api" "score_api" {
  org_id     = zitadel_org.home.id
  project_id = zitadel_project.score.id
  name       = "score-api"

  auth_method_type = "API_AUTH_METHOD_TYPE_BASIC"
}

resource "zitadel_application_oidc" "score_web" {
  org_id     = zitadel_org.home.id
  project_id = zitadel_project.score.id
  name       = "score-web-app"

  redirect_uris             = ["https://${local.hosts.score[0]}/redirect.html"]
  post_logout_redirect_uris = ["https://${local.hosts.score[0]}/"]
  response_types            = ["OIDC_RESPONSE_TYPE_CODE"]
  grant_types               = ["OIDC_GRANT_TYPE_AUTHORIZATION_CODE", "OIDC_GRANT_TYPE_REFRESH_TOKEN"]
  app_type                  = "OIDC_APP_TYPE_USER_AGENT"
  auth_method_type          = "OIDC_AUTH_METHOD_TYPE_NONE"

  id_token_role_assertion = true
}

resource "zitadel_application_oidc" "score_native" {
  org_id     = zitadel_org.home.id
  project_id = zitadel_project.score.id
  name       = "score-native-app"

  redirect_uris    = ["app.wvl.score://callback", "http://localhost:7005/"]
  response_types   = ["OIDC_RESPONSE_TYPE_CODE"]
  grant_types      = ["OIDC_GRANT_TYPE_AUTHORIZATION_CODE", "OIDC_GRANT_TYPE_REFRESH_TOKEN"]
  app_type         = "OIDC_APP_TYPE_NATIVE"
  auth_method_type = "OIDC_AUTH_METHOD_TYPE_NONE"

  id_token_role_assertion = true
}

# --- memo ---------------------------------------------------------------------
# memos, at the memo host.

resource "zitadel_project" "memo" {
  name   = "memo"
  org_id = zitadel_org.home.id

  project_role_assertion = true
  project_role_check     = true
  has_project_check      = true
}

resource "zitadel_project_role" "memo_family" {
  org_id       = zitadel_org.home.id
  project_id   = zitadel_project.memo.id
  role_key     = "family"
  display_name = "family"
  group        = "family"
}

resource "zitadel_application_oidc" "memo" {
  org_id     = zitadel_org.home.id
  project_id = zitadel_project.memo.id
  name       = "memo"

  redirect_uris             = ["https://${local.hosts.memo}/auth/callback"]
  post_logout_redirect_uris = ["https://${local.hosts.memo}"]
  response_types            = ["OIDC_RESPONSE_TYPE_CODE"]
  grant_types               = ["OIDC_GRANT_TYPE_AUTHORIZATION_CODE"]

  app_type         = "OIDC_APP_TYPE_WEB"
  auth_method_type = "OIDC_AUTH_METHOD_TYPE_BASIC"
}

# --- keuken -------------------------------------------------------------------
# KitchenOwl, at the keuken host, and its app.

resource "zitadel_project" "keuken" {
  name   = "keuken"
  org_id = zitadel_org.home.id

  project_role_assertion = true
  project_role_check     = true
  has_project_check      = true
}

resource "zitadel_project_role" "keuken_family" {
  org_id       = zitadel_org.home.id
  project_id   = zitadel_project.keuken.id
  role_key     = "family"
  display_name = "family"
  group        = "family"
}

resource "zitadel_application_oidc" "kitchen_owl" {
  org_id     = zitadel_org.home.id
  project_id = zitadel_project.keuken.id
  name       = "kitchen owl web-app"

  redirect_uris = [
    "https://${local.hosts.keuken}/signin/redirect",
    "kitchenowl:/signin/redirect",
  ]
  response_types   = ["OIDC_RESPONSE_TYPE_CODE"]
  grant_types      = ["OIDC_GRANT_TYPE_AUTHORIZATION_CODE", "OIDC_GRANT_TYPE_REFRESH_TOKEN"]
  app_type         = "OIDC_APP_TYPE_NATIVE"
  auth_method_type = "OIDC_AUTH_METHOD_TYPE_BASIC"
}

# --- wishlist -----------------------------------------------------------------
# Wishlist, at the wishlist host.

resource "zitadel_project" "wishlist" {
  name   = "wishlist"
  org_id = zitadel_org.home.id

  project_role_assertion = true
  project_role_check     = true
  has_project_check      = true
}

resource "zitadel_project_role" "wishlist_family" {
  org_id       = zitadel_org.home.id
  project_id   = zitadel_project.wishlist.id
  role_key     = "family"
  display_name = "family"
  group        = "family"
}

resource "zitadel_application_oidc" "wishlist" {
  org_id     = zitadel_org.home.id
  project_id = zitadel_project.wishlist.id
  name       = "wishlist"

  redirect_uris    = ["https://${local.hosts.wishlist}/login"]
  response_types   = ["OIDC_RESPONSE_TYPE_CODE"]
  grant_types      = ["OIDC_GRANT_TYPE_AUTHORIZATION_CODE"]
  app_type         = "OIDC_APP_TYPE_WEB"
  auth_method_type = "OIDC_AUTH_METHOD_TYPE_BASIC"
}

# --- drive --------------------------------------------------------------------
# File Browser Quantum, at the drive host.

resource "zitadel_project" "drive" {
  name   = "drive"
  org_id = zitadel_org.home.id

  project_role_assertion = true
  project_role_check     = true
  has_project_check      = true
}

# TODO: verfiy this role works
# TODO: this role needs to exist cross service, needs to be moved out.
resource "zitadel_project_role" "drive_family" {
  org_id       = zitadel_org.home.id
  project_id   = zitadel_project.drive.id
  role_key     = "family"
  display_name = "family"
  group        = "family"
}

resource "zitadel_application_oidc" "drive" {
  org_id     = zitadel_org.home.id
  project_id = zitadel_project.drive.id
  name       = "drive"

  redirect_uris = ["https://${local.hosts.drive}/api/auth/oidc/callback"]

  post_logout_redirect_uris = ["https://${local.hosts.drive}/login"]

  response_types   = ["OIDC_RESPONSE_TYPE_CODE"]
  grant_types      = ["OIDC_GRANT_TYPE_AUTHORIZATION_CODE"]
  app_type         = "OIDC_APP_TYPE_USER_AGENT"
  auth_method_type = "OIDC_AUTH_METHOD_TYPE_NONE"

  access_token_type           = "OIDC_TOKEN_TYPE_JWT"
  id_token_role_assertion     = true
  id_token_userinfo_assertion = true
}

# --- photos -------------------------------------------------------------------
# immich, at the photos host, and its app.

resource "zitadel_project" "photos" {
  name   = "photos"
  org_id = zitadel_org.home.id

  project_role_assertion = true
  project_role_check     = true
  has_project_check      = true
}

resource "zitadel_project_role" "photos_family" {
  org_id       = zitadel_org.home.id
  project_id   = zitadel_project.photos.id
  role_key     = "family"
  display_name = "family"
  group        = "family"
}

resource "zitadel_application_oidc" "immich" {
  org_id     = zitadel_org.home.id
  project_id = zitadel_project.photos.id
  name       = "immich"

  redirect_uris = [
    "https://${local.hosts.photos}/auth/login",
    "https://${local.hosts.photos}/user-settings",
    "https://${local.hosts.photos}/api/oauth/mobile-redirect",
  ]
  response_types   = ["OIDC_RESPONSE_TYPE_CODE"]
  grant_types      = ["OIDC_GRANT_TYPE_AUTHORIZATION_CODE"]
  app_type         = "OIDC_APP_TYPE_USER_AGENT"
  auth_method_type = "OIDC_AUTH_METHOD_TYPE_NONE"

  access_token_type           = "OIDC_TOKEN_TYPE_JWT"
  access_token_role_assertion = true
  id_token_role_assertion     = true
}

# --- home ---------------------------------------------------------------------
# Home Assistant, on plop, reached on the LAN and the tailnet.

resource "zitadel_project" "home" {
  name   = "home"
  org_id = zitadel_org.home.id

  project_role_assertion = true
  project_role_check     = true
  has_project_check      = true
}

resource "zitadel_project_role" "home_family" {
  org_id       = zitadel_org.home.id
  project_id   = zitadel_project.home.id
  role_key     = "family"
  display_name = "family"
  group        = "family"
}

resource "zitadel_application_oidc" "home_assistant" {
  org_id     = zitadel_org.home.id
  project_id = zitadel_project.home.id
  name       = "home assistant"

  redirect_uris  = [for o in local.lan_origins.home_assistant : "${o}/auth/openid/callback"]
  response_types = ["OIDC_RESPONSE_TYPE_CODE"]
  grant_types    = ["OIDC_GRANT_TYPE_AUTHORIZATION_CODE"]

  app_type          = "OIDC_APP_TYPE_WEB"
  auth_method_type  = "OIDC_AUTH_METHOD_TYPE_BASIC"
  access_token_type = "OIDC_TOKEN_TYPE_JWT"
}

# --- test-server --------------------------------------------------------------
# arcane, on plop, reached on the LAN and the tailnet.

resource "zitadel_project" "test_server" {
  name   = "test-server"
  org_id = zitadel_org.home.id

  project_role_check = true
  has_project_check  = true
}

resource "zitadel_project_role" "test_server_admin" {
  org_id       = zitadel_org.home.id
  project_id   = zitadel_project.test_server.id
  role_key     = "admin"
  display_name = "admin"
  group        = "admin"
}

resource "zitadel_application_oidc" "arcane" {
  org_id     = zitadel_org.home.id
  project_id = zitadel_project.test_server.id
  name       = "arcane"

  redirect_uris  = [for o in local.lan_origins.arcane : "${o}/auth/oidc/callback"]
  response_types = ["OIDC_RESPONSE_TYPE_CODE"]
  grant_types    = ["OIDC_GRANT_TYPE_AUTHORIZATION_CODE"]

  app_type         = "OIDC_APP_TYPE_WEB"
  auth_method_type = "OIDC_AUTH_METHOD_TYPE_BASIC"
  dev_mode         = true
}

# --- outputs --------------------------------------------------------------

output "zitadel_apps" {
  description = "New client ids and secrets for the cutover. `tofu output -json zitadel_apps`."
  sensitive   = true
  value = {
    "status/gatus"               = { kind = "oidc", client_id = zitadel_application_oidc.gatus.client_id, client_secret = zitadel_application_oidc.gatus.client_secret }
    "tasks/donetick"             = { kind = "oidc", client_id = zitadel_application_oidc.donetick.client_id, client_secret = zitadel_application_oidc.donetick.client_secret }
    "Score/score-web-app"        = { kind = "oidc", client_id = zitadel_application_oidc.score_web.client_id, client_secret = zitadel_application_oidc.score_web.client_secret }
    "Score/score-native-app"     = { kind = "oidc", client_id = zitadel_application_oidc.score_native.client_id, client_secret = zitadel_application_oidc.score_native.client_secret }
    "Score/score-api"            = { kind = "api", client_id = zitadel_application_api.score_api.client_id, client_secret = zitadel_application_api.score_api.client_secret }
    "memo/memo"                  = { kind = "oidc", client_id = zitadel_application_oidc.memo.client_id, client_secret = zitadel_application_oidc.memo.client_secret }
    "keuken/kitchen owl web-app" = { kind = "oidc", client_id = zitadel_application_oidc.kitchen_owl.client_id, client_secret = zitadel_application_oidc.kitchen_owl.client_secret }
    "drive/drive"                = { kind = "oidc", client_id = zitadel_application_oidc.drive.client_id, client_secret = zitadel_application_oidc.drive.client_secret }
    "wishlist/wishlist"          = { kind = "oidc", client_id = zitadel_application_oidc.wishlist.client_id, client_secret = zitadel_application_oidc.wishlist.client_secret }
    "photos/immich"              = { kind = "oidc", client_id = zitadel_application_oidc.immich.client_id, client_secret = zitadel_application_oidc.immich.client_secret }
    "home/home assistant"        = { kind = "oidc", client_id = zitadel_application_oidc.home_assistant.client_id, client_secret = zitadel_application_oidc.home_assistant.client_secret }
    "docker/arcane"              = { kind = "oidc", client_id = zitadel_application_oidc.arcane.client_id, client_secret = zitadel_application_oidc.arcane.client_secret }
  }
}

output "zitadel_project_ids" {
  value = {
    status   = zitadel_project.status.id
    tasks    = zitadel_project.tasks.id
    Score    = zitadel_project.score.id
    memo     = zitadel_project.memo.id
    keuken   = zitadel_project.keuken.id
    drive    = zitadel_project.drive.id
    wishlist = zitadel_project.wishlist.id
    photos   = zitadel_project.photos.id
    home     = zitadel_project.home.id
    docker   = zitadel_project.test_server.id
  }
}
