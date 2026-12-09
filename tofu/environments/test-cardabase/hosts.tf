# Every name this environment answers on. bumba passes cardabase.test.wvl.app
# and its subdomains to this environment's traefik (./traefik.tf); a new name
# needs only a router there.

locals {
  # Each test environment takes one name under test.wvl.app.
  domain = "cardabase.test.wvl.app"

  hosts = {
    api = "api.${local.domain}"
  }

  # Production's Zitadel, the issuer of the app's tokens.
  zitadel_domain = "auth.wvl.app"
  issuer         = "https://${local.zitadel_domain}"
}
