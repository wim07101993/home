# Every name this environment answers on. bumba passes nextgen.test.wvl.app
# and its subdomains to this environment's traefik (./traefik.tf); a new name
# needs only a router there.

locals {
  # Each test environment takes one name under test.wvl.app.
  domain = "nextgen.test.wvl.app"

  hosts = {
    # The nextgen server: its API, and the Console its admins sign in to.
    server = "zitadel.${local.domain}"
    # The login app, and the issuer of the Home project's applications.
    login = "auth.${local.domain}"

    # Production's apps, signing in against nextgen.
    status    = "status.${local.domain}"
    tasks     = "tasks.${local.domain}"
    keuken    = "keuken.${local.domain}"
    memo      = "memo.${local.domain}"
    drive     = "drive.${local.domain}"
    score     = "score.${local.domain}"
    score_api = "score-api.${local.domain}"
  }
}
