# Where each app is served in this environment. The test environments have a
# hosts.tf of their own.
locals {
  hosts = {
    auth      = "auth.wvl.app"
    status    = "status.wvl.app"
    ntfy      = "ntfy.wvl.app"
    music     = "music.wvl.app"
    memo      = "memo.wvl.app"
    keuken    = "keuken.wvl.app"
    drive     = "drive.wvl.app"
    photos    = "photos.wvl.app"
    tasks     = ["tasks.wvl.app", "todo.wvl.app"]
    score     = ["score.wvl.app", "partituren.wvl.app"]
    score_api = "score-api.wvl.app"
    it_tools  = "it-tools.wvl.app"
    homepage  = "homepage.wvl.app"
    wishlist  = "lijstjes.wvl.app"

    # The traefik dashboards.
    traefik_bumba = "wvl.app"
    traefik_mindy = "traefik.wvl.app"
  }

  # The apps on plop reached without traefik, on the LAN and the tailnet.
  lan_origins = {
    home_assistant = [
      "https://plop.home:${local.plop_ports.home_assistant}",
      "http://${var.plop_addr}:${local.plop_ports.home_assistant}",
      "http://plop.home:${local.plop_ports.home_assistant}",
    ]
    arcane = [
      "http://${var.plop_addr}:${local.plop_ports.arcane}",
      "http://plop.home:${local.plop_ports.arcane}",
    ]
  }

  # Zitadel's endpoints, for the apps that are given each one.
  issuer = "https://${local.hosts.auth}"
}
