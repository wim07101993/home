resource "docker_image" "this" {
  name         = "wim07101993/banki:v0.2.0"
  keep_locally = true
}

resource "docker_container" "this" {
  name    = "banki"
  image   = docker_image.this.image_id
  restart = "unless-stopped"

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]

  env = [
    "BANKI_DATABASE_URL=${join(" ", [
      "user=${postgresql_role.this.name}",
      "password=${random_password.db.result}",
      "host=db",
      "port=5432",
      "dbname=${postgresql_database.this.name}",
      "sslmode=disable",
    ])}",

    # Over the internet, like any other client: KitchenOwl's host is mindy's
    # traefik.
    "BANKI_KITCHENOWL_URL=${var.kitchenowl_url}",
    "BANKI_KITCHENOWL_TOKEN=${var.kitchenowl_token}",
  ]

  # banki has no login: whoever reaches this port imports into KitchenOwl. So
  # the tailnet, and nowhere else.
  ports {
    internal = 8080
    external = var.host_port
    ip       = var.tailscale_ip
  }

  networks_advanced {
    name    = var.db_network
    aliases = ["banki"]
  }
}
