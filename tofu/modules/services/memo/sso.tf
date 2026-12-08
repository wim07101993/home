# memos keeps its sign-in providers in its own database, not in its config, so
# tofu writes the one it signs in with there: one row in `idp`, which memos
# reads again on every request. As memos' own role, which owns the table.
#
# memos creates the table at its first start, hence the retries. Removing
# var.oidc leaves the row; delete it in memos' settings.
resource "terraform_data" "sso" {
  count = var.oidc == null ? 0 : 1

  triggers_replace = [sha256(local.sso_config)]

  provisioner "local-exec" {
    interpreter = ["bash", "-c"]
    command     = <<-EOT
      for i in $(seq 60); do
        psql -v ON_ERROR_STOP=1 --no-psqlrc -q -v config="$SSO_CONFIG" <<'SQL' && exit 0
      INSERT INTO idp (uid, name, type, identifier_filter, config)
      VALUES ('home', 'Home', 'OAUTH2', '', :'config'::jsonb)
      ON CONFLICT (uid) DO UPDATE SET name = EXCLUDED.name, type = EXCLUDED.type, config = EXCLUDED.config;
      SQL
        sleep 2
      done
      exit 1
    EOT

    environment = {
      PGHOST     = var.db_address.host
      PGPORT     = var.db_address.port
      PGDATABASE = postgresql_database.this.name
      PGUSER     = postgresql_role.this.name
      PGPASSWORD = random_password.db.result
      PGSSLMODE  = "disable"
      SSO_CONFIG = local.sso_config
    }
  }

  depends_on = [docker_container.this]
}

locals {
  # memos' OAuth2Config, as protojson writes it.
  sso_config = var.oidc == null ? "" : jsonencode({
    clientId     = var.oidc.client_id
    clientSecret = var.oidc.client_secret
    authUrl      = var.oidc.auth_url
    tokenUrl     = var.oidc.token_url
    userInfoUrl  = var.oidc.user_info_url
    scopes       = var.oidc.scopes
    fieldMapping = {
      identifier  = var.oidc.field_mapping.identifier
      displayName = var.oidc.field_mapping.display_name
      email       = var.oidc.field_mapping.email
      avatarUrl   = var.oidc.field_mapping.avatar_url
    }
  })
}
