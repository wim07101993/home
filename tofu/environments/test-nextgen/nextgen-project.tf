# Production's Home org, as a nextgen project. In nextgen a project is the
# boundary of its users, as the org is in v4, so production's projects become
# applications of this one project and the family keeps one account.
#
# gatus, kitchen owl, memo, donetick and drive run here too, against their
# clients (./plop.tf). Copied from production's
# registrations in ../production/zitadel-projects.tf: when one changes, change
# it here too.
#
# Not declared, and why:
#
#   home assistant    dropped from the test
#   arcane            only http redirect URIs; nextgen takes https, or http on
#                     a loopback host
#   photos            no instance here to test it with
#   score             public clients (PKCE, no secret): the API takes only
#                     confidential ones until public-client create is
#                     unlocked. score runs here regardless (./plop.tf), with
#                     the client ids it will get: score-web, score-native.
#   donetick, drive   public in production too, but declared here as
#                     confidential, with a secret: donetick sends one anyway,
#                     and File Browser takes one.
#   score-api         an API application for token introspection; protected
#                     APIs and introspection are a later step (ADR 082 §5)
#   custom schemes    donetick://auth/oauth2, app.wvl.score://callback and
#                     kitchen owl's kitchenowl:/signin/redirect: a declared
#                     client's redirect URIs are http or https only
#
# And what no declared application can carry yet:
#
#   - OpenID Connect. The server issues no ID token and serves no userinfo or
#     openid-configuration: it is an OAuth server only until ADR 082 step 3.
#     gatus needs it, so it does not sign in yet.
#   - Roles. The family/admin/score_* project roles, role assertion and
#     project role checks have no equivalent until roles reach tokens (#425).
#   - post_logout_redirect_uris, access_token_type and the id_token_*
#     assertions: there is no such field.

resource "zitadel_project" "home" {
  name = "Home"

  # The default user schema, `human-user`, which the login flow in the release
  # below names. The default flow it also seeds serves no login: a login only
  # starts from a flow the deployed release pins.
  seed_defaults = true

  depends_on = [terraform_data.server_reachable]
}

# The login app's origin: the one the project is served at, and its issuer.
resource "zitadel_project_origin" "login" {
  provider = zitadel.home

  pattern = "https://${local.hosts.login}"
  kind    = "primary"
}

locals {
  applications = {
    memo = {
      name = "memo"
      clients = {
        web = {
          type          = "confidential"
          grant_types   = ["authorization_code"]
          redirect_uris = ["https://${local.hosts.memo}/auth/callback"]
        }
      }
    }
    donetick = {
      name = "donetick"
      clients = {
        app = {
          type          = "confidential"
          grant_types   = ["authorization_code"]
          redirect_uris = ["https://${local.hosts.tasks}/auth/oauth2"]
        }
      }
    }
    drive = {
      name = "drive"
      clients = {
        web = {
          type          = "confidential"
          grant_types   = ["authorization_code"]
          redirect_uris = ["https://${local.hosts.drive}/api/auth/oidc/callback"]
        }
      }
    }
    kitchen-owl = {
      name = "kitchen owl"
      clients = {
        web = {
          type          = "confidential"
          grant_types   = ["authorization_code", "refresh_token"]
          redirect_uris = ["https://${local.hosts.keuken}/signin/redirect"]
        }
      }
    }
    gatus = {
      name = "gatus"
      clients = {
        web = {
          type          = "confidential"
          grant_types   = ["authorization_code", "refresh_token"]
          redirect_uris = ["https://${local.hosts.status}/authorization-code/callback"]
        }
      }
    }
  }

  # Every client, by its client_id: the application's slug and its own.
  clients = merge([
    for slug, app in local.applications : {
      for name, client in app.clients : "${slug}-${name}" => client
    }
  ]...)

  # A confidential client's secret is a project variable the release names,
  # never the value.
  client_secret_variables = {
    for id, client in local.clients : id => "${upper(replace(id, "-", "_"))}_SECRET"
    if client.type == "confidential"
  }

  # The Home project's issuer, through the login app's proxy (ADR 081,
  # 2026-11-25 amendment). The endpoints a browser visits are under it; the
  # ones a client calls itself are on the server, at the same project path.
  issuer         = "https://${local.hosts.login}/__nextgen/oauth/${zitadel_project.home.id}"
  oauth_back_end = "https://${local.hosts.server}/oauth/${zitadel_project.home.id}"
}

resource "random_password" "client_secret" {
  for_each = local.client_secret_variables

  length  = 48
  special = false
}

resource "zitadel_variable" "client_secret" {
  for_each = local.client_secret_variables
  provider = zitadel.home

  name             = each.value
  kind             = "primary"
  value_wo         = random_password.client_secret[each.key].result
  value_wo_version = "1"
}

resource "zitadel_release" "home" {
  provider = zitadel.home

  # nextgen's default login flow (packages/config/defaults/default-login.json
  # in zitadel/nextgen, without `$schema`): email, then password, and sign-up.
  # Its `done` step completes with `redirect`, not the default's `show`, so the
  # login returns to the application that asked for it; `show` would send the
  # browser to the login app's own post-sign-in page.
  flow_definitions = [file("${path.module}/flows/default-login.json")]

  applications = [
    for slug, app in local.applications : jsonencode({
      slug = slug
      name = app.name
      clients = [
        for name, client in app.clients : merge(
          {
            slug          = name
            client_id     = "${slug}-${name}"
            type          = client.type
            grant_types   = client.grant_types
            redirect_uris = client.redirect_uris
          },
          # A Terraform string writes the ${{ NAME }} reference as $${{ NAME }}.
          client.type == "confidential" ? { secret = "$${{ ${local.client_secret_variables["${slug}-${name}"]} }}" } : {},
        )
      ]
    })
  ]

  oauth   = jsonencode({ enabled = true })
  message = "Production's applications, as far as nextgen takes them"
}

resource "zitadel_deployment" "home" {
  provider = zitadel.home

  release_id = zitadel_release.home.id
  message    = "Deployed by tofu"

  # A deploy is refused while a variable the release names has no value.
  depends_on = [zitadel_variable.client_secret]

  # A new primary origin serves nothing until the next deployment.
  lifecycle {
    replace_triggered_by = [zitadel_project_origin.login]
  }
}
