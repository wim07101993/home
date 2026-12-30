locals {
  plugins_folder = "/plugins"

  plugins = {
    "navibeat-mixes" = {
      repo    = "nenadjokic/navibeat-mixes"
      version = "v0.9.37"
      sha256  = "eef5b9df7211076c252de65513486ff6a7d1a6fa9e726dd9a5ba698a0e41a1d7"
      # The build for navidrome 0.64+. From 0.9.20 to 0.9.34 it was
      # navibeat-mixes-navidrome-0.64.ndp; since 0.9.35 that name is the 0.63
      # build's. Renovate bumps the version and runs repin-plugins.sh for the
      # sha256, but does not notice a rename: check the asset names.
      asset = "navibeat-mixes.ndp"
    }
  }
}

data "http" "plugin" {
  for_each = local.plugins

  url = "https://github.com/${each.value.repo}/releases/download/${each.value.version}/${each.value.asset}"

  lifecycle {
    postcondition {
      condition     = sha256(self.response_body_base64) == each.value.sha256
      error_message = "${each.key} ${each.value.version} does not match its pinned sha256. The pin hashes the base64 of the asset, not the file: curl -sL <asset url> | base64 -w0 | sha256sum."
    }
  }
}
