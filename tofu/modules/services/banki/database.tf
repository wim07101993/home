resource "random_password" "db" {
  length  = 32
  special = false
}

resource "postgresql_role" "this" {
  name     = "banki"
  login    = true
  password = random_password.db.result
  inherit  = false
}

# The uploaded transactions, the patterns, and which accounts are whose.
resource "postgresql_database" "this" {
  name  = "banki"
  owner = postgresql_role.this.name

  lifecycle {
    prevent_destroy = true
  }
}
