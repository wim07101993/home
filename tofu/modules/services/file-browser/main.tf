locals {
  # What lasts only until the container is replaced: the users and shares
  # without var.data_path, and the shares without a source.
  in_memory = merge(
    var.data_path == null ? { "/home/filebrowser/data" = "mode=1777" } : {},
    { for s in var.shares : "/files/${s.dir}" => "mode=1777" if s.source == null },
  )

  configPath = "/home/filebrowser/config.yaml"
  config = {
    http = {
      port = 80

      # Traefik terminates TLS. Without this the OIDC redirect_uri is built as
      # http://, which zitadel rejects.
      trustProxyHeaders = true
    }

    server = {
      # EXPLICIT so filebrowser never creates a fresh, empty database somewhere
      # else and silently abandons the real one -- users, shares and all.
      database = {
        path = "/home/filebrowser/data/database.sqlite"
      }

      # The default, tmp under the image's home directory, cannot be created
      # because uid remapping
      cacheDir = "/tmp/filebrowser"

      # Group-writable and setgid, so what filebrowser creates stays users' and
      # wim's Unison can still write to it. Filebrowser chmods new folders to
      # this mode, so the default, 755, also drops the setgid bit.
      filesystem = {
        createFilePermission      = "664"
        createDirectoryPermission = "2775"
      }

      sources = [for s in var.shares : {
        path = "/files/${s.dir}"
        name = s.name
        config = {
          defaultEnabled     = s.default_enabled
          readOnly           = s.read_only
          defaultUserScope   = "/"
          defaultPermissions = var.file_permissions
        }
      }]
    }

    auth = {
      adminUsername = "admin"
      adminPassword = random_password.admin.result

      methods = {
        password = {
          enabled = true
          signup  = false
        }

        oidc = merge({
          enabled        = true
          issuerUrl      = var.oidc.issuer_url
          clientId       = var.oidc.client_id
          scopes         = "openid profile email groups"
          userIdentifier = "preferred_username"
          createUser     = true
          # TODO verify this works
          groupsClaim = "groups"
          adminGroup  = var.oidc_admin_group
          }, {
          for k, v in { clientSecret = var.oidc.client_secret } : k => v if v != null
        })
      }
    }

    userDefaults = {
      account = {
        permissions = var.user_permissions
      }
    }
  }
}

resource "random_password" "admin" {
  length  = 32
  special = false
}

resource "docker_image" "this" {
  name         = "gtstef/filebrowser:2.1.0-stable-slim"
  keep_locally = true
}

resource "docker_container" "this" {
  name    = "${var.name_prefix}filebrowser"
  image   = docker_image.this.image_id
  restart = "unless-stopped"

  # A host account's files are only its own outside the daemon's user
  # namespace remapping.
  userns_mode = var.host_account == null ? null : "host"

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]

  env = ["FILEBROWSER_CONFIG=${local.configPath}"]

  upload {
    file    = local.configPath
    content = yamlencode(local.config)
  }

  # umask 002 keeps the parent folders an upload creates group-writable too.
  user       = var.host_account == null ? null : var.host_account.user
  group_add  = var.host_account == null ? null : var.host_account.groups
  entrypoint = ["/bin/sh", "-c", "umask 002 && exec ./filebrowser"]

  dynamic "ports" {
    for_each = var.host_port == null ? [] : [var.host_port]
    content {
      internal = 80
      external = ports.value
      ip       = var.tailscale_ip
    }
  }

  dynamic "mounts" {
    for_each = var.data_path == null ? [] : [var.data_path]
    content {
      type   = "bind"
      source = mounts.value
      target = "/home/filebrowser/data"
    }
  }

  tmpfs = length(local.in_memory) == 0 ? null : local.in_memory

  # Never onto a symlink: Docker follows a symlinked target inside the
  # container and mounts at the link's destination, leaving /files/<dir> a
  # link, and filebrowser then builds paths like
  # /files/audio/mnt/rafiki/audio/... from the resolved name.
  #
  # rslave for audio-archive, an automount: the NFS mount the first access
  # triggers on the host only reaches the container through propagation.
  dynamic "mounts" {
    for_each = { for s in var.shares : s.dir => s if s.source != null }
    content {
      type      = "bind"
      source    = mounts.value.source
      target    = "/files/${mounts.key}"
      read_only = mounts.value.read_only

      bind_options {
        propagation = "rslave"
      }
    }
  }

  networks_advanced {
    name = docker_network.traefik.name
  }
}

# Shared with traefik and nothing else.
resource "docker_network" "traefik" {
  name       = "${var.name_prefix}traefik-filebrowser"
  driver     = "bridge"
  attachable = false
  ingress    = false
  ipv6       = false
}
