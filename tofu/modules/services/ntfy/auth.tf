# The phone app's login.
resource "random_password" "wim" {
  length  = 32
  special = false
}

resource "random_password" "gatus" {
  length  = 32
  special = false
}

resource "random_password" "gatus_token" {
  length  = 29
  special = false
  upper   = false
}

resource "random_password" "donetick" {
  length  = 32
  special = false
}

resource "random_password" "donetick_token" {
  length  = 29
  special = false
  upper   = false
}

resource "random_password" "samson" {
  length  = 32
  special = false
}

resource "random_password" "samson_token" {
  length  = 29
  special = false
  upper   = false
}

# The daily tofu apply on plop's Forgejo runner, reporting what it did.
resource "random_password" "forgejo" {
  length  = 32
  special = false
}

resource "random_password" "forgejo_token" {
  length  = 29
  special = false
  upper   = false
}
