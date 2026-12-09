# A project's login app: what `zitadel setup --framework next` scaffolds, in
# ./source. Nextgen's server is only an API; a project's sign-in page, and the
# issuer its applications sign in with, is an app that hosts the login and
# forwards /__nextgen to the server.

locals {
  # Only the sources: a local `npm install` or `next build` must not rebuild
  # the image, and must not make listing the files take minutes.
  sources = sort([
    for f in fileset("${path.module}/source", "**") : f
    if !startswith(f, "node_modules/") && !startswith(f, ".next/")
  ])

  sdk_version = var.sdk_version == "latest" ? jsondecode(data.http.sdk_latest[0].response_body).version : var.sdk_version
}

data "http" "sdk_latest" {
  count = var.sdk_version == "latest" ? 1 : 0

  url = "https://registry.npmjs.org/@zitadel/sdk-next/latest"

  lifecycle {
    postcondition {
      condition     = self.status_code == 200
      error_message = "npm did not answer with @zitadel/sdk-next's latest release."
    }
  }
}

# Built on the host's daemon, from ./source sent as the build context. Built
# after the project exists: Next.js inlines the project id into the browser
# bundle.
resource "docker_image" "this" {
  name         = "zitadel-nextgen-login:local"
  keep_locally = false

  build {
    context = "${path.module}/source"
    build_args = {
      NEXT_PUBLIC_ZITADEL_PROJECT_ID = var.project_id
      ZITADEL_SDK_VERSION            = local.sdk_version
    }

    # The default, buildx, builds on the local docker of the machine tofu runs
    # on and then looks for the image on the host (provider 4.7.0). The legacy
    # builder goes through the provider's own connection.
    use_legacy_builder = true
  }

  triggers = {
    sources     = sha1(join("", [for f in local.sources : filesha1("${path.module}/source/${f}")]))
    project_id  = var.project_id
    sdk_version = local.sdk_version
  }
}

resource "docker_container" "this" {
  name    = "zitadel-nextgen-login"
  image   = docker_image.this.image_id
  restart = "unless-stopped"

  env = [
    # Server side only: the browser reaches the server through /__nextgen here.
    "ZITADEL_URL=http://nextgen:8080",
    "ZITADEL_PROJECT_ID=${var.project_id}",
    "ZITADEL_PROJECT_SECRET=${var.project_secret}",
    "ZITADEL_ENVIRONMENT=production",
    "ZITADEL_ISSUER=https://${var.host}",
  ]

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]

  networks_advanced {
    name    = var.server_network
    aliases = ["login"]
  }
}
