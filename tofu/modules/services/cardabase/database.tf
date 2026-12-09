resource "random_password" "db" {
  length  = 32
  special = false
}

resource "postgresql_role" "this" {
  name     = local.db_name
  login    = true
  password = random_password.db.result
  inherit  = false
}

resource "postgresql_database" "this" {
  name  = local.db_name
  owner = postgresql_role.this.name

  lifecycle {
    prevent_destroy = true
  }
}

locals {
  # The prefix too, so two environments can share a cluster.
  db_name = replace("${var.name_prefix}cardabase", "-", "_")
}
