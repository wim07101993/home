# The nextgen server: its API, and the Console. traefik and the login app reach
# it on its network, as `nextgen`.

resource "docker_network" "this" {
  name       = "zitadel-nextgen"
  driver     = "bridge"
  attachable = false
  ingress    = false
  ipv6       = false
}

# The tag's current digest on the registry, so an apply follows a moving tag
# such as `latest` instead of keeping the image it pulled first.
data "docker_registry_image" "this" {
  name = var.image
}

# Pulled by that digest: under the tag, the provider finds the copy it pulled
# before on the host and does not pull again (4.7.0).
resource "docker_image" "this" {
  name         = "${replace(var.image, "/:[^:/]+$/", "")}@${data.docker_registry_image.this.sha256_digest}"
  keep_locally = true
}

resource "docker_volume" "data" {
  name = "zitadel-nextgen-data"
}

# Wraps every project's key encryption key. Losing it makes every project's
# secrets unreadable, which for a test instance only means starting over.
resource "tls_private_key" "master" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "random_password" "operator" {
  length  = 24
  special = false
}

resource "docker_container" "this" {
  name    = "zitadel-nextgen"
  image   = docker_image.this.image_id
  restart = "unless-stopped"

  # The image's own default is `--migrate`; arguments replace it, so keep it.
  # A user file is imported once and skipped while the user exists.
  command = ["--migrate", "--user-file", "/etc/nextgen/admin-user.json"]

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]

  # Found without -c: /etc/nextgen is on the server's search path.
  upload {
    file = "/etc/nextgen/nextgen.yaml"
    content = yamlencode({
      server = {
        address     = ":8080"
        public_base = "https://${var.host}"

        # The key is configured, so never mint one into the data volume.
        generate_master_key = false
        master_keys = {
          master-key = {
            use_for_encryption = true
            private_key        = tls_private_key.master.private_key_pem_pkcs8
          }
        }
      }

      database = {
        postgres = "postgres://${postgresql_role.this.name}:${random_password.db.result}@db:5432/${postgresql_database.this.name}?sslmode=disable"
      }

      platform = {
        bootstrap_project = true
        operators         = [var.operator.id]
      }

      # The applications' authorization server. Off by default.
      oauth = { enabled = true }

      console = { analytics = { enabled = false } }
    })
  }

  upload {
    file = "/etc/nextgen/admin-user.json"
    content = jsonencode({
      header = {
        project_id = "proj_platform"
        team_id    = var.operator.team
        schema_url = "https://zitadel.com/schemas/v1/default-human-user.json"
        id         = var.operator.id
      }
      attributes = {
        username               = var.operator.email
        email                  = var.operator.email
        "zitadel.source"       = "cli"
        "zitadel.default_user" = true
      }
      authenticators = {
        password = {
          encoded_hash    = random_password.operator.bcrypt_hash
          change_required = false
        }
      }
    })
  }

  volumes {
    volume_name    = docker_volume.data.name
    container_path = "/var/lib/zitadel/nextgen-data"
  }

  networks_advanced {
    name    = docker_network.this.name
    aliases = ["nextgen"]
  }

  networks_advanced {
    name = var.db_network
  }

  wait         = true
  wait_timeout = 300

  # The image has bash but no curl.
  healthcheck {
    test = [
      "CMD", "bash", "-c",
      "exec 3<>/dev/tcp/127.0.0.1/8080 && printf 'GET /readyz HTTP/1.0\\r\\n\\r\\n' >&3 && head -n1 <&3 | grep -q ' 200 '",
    ]
    interval     = "10s"
    timeout      = "10s"
    retries      = 5
    start_period = "30s"
  }
}
