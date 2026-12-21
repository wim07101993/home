resource "docker_network" "this" {
  name       = "home-assistant"
  driver     = "bridge"
  attachable = false
  ingress    = false
  ipv6       = false

  # A fixed bridge name, so plop's firewall can let this network, and only this
  # one, reach the matter server. See nix/hosts/plop/default.nix.
  options = {
    "com.docker.network.bridge.name" = "br-homeassist"
  }
}

# --- home assistant ------------------------------------------------------

resource "docker_image" "this" {
  name         = "homeassistant/home-assistant:2026.12.3"
  keep_locally = true
}

resource "docker_container" "this" {
  name    = "home-assistant"
  image   = docker_image.this.image_id
  restart = "unless-stopped"

  env = ["TZ=Europe/Brussels"]

  security_opts = ["no-new-privileges:true"]

  capabilities {
    drop = ["ALL"]
  }

  ports {
    internal = 8123
    external = var.host_port
  }

  ports {
    internal = 5683
    external = var.coiot_port
    protocol  = "udp"
  }

  volumes {
    host_path      = "/docker-volumes/homeassistant/config"
    container_path = "/config"
  }

  upload {
    file = "/config/configuration.yaml"
    content = templatefile("${path.module}/configuration.yaml.tftpl", {
      discovery_url = var.oidc.discovery_url
      client_id     = var.oidc.client_id
      client_secret = var.oidc.client_secret
      tailscale_ip  = var.tailscale_ip
    })
  }

  # Host time and the system bus. dbus is what lets Home Assistant see
  # Bluetooth adapters on the host.
  volumes {
    host_path      = "/etc/localtime"
    container_path = "/etc/localtime"
    read_only      = true
  }

  volumes {
    host_path      = "/run/dbus"
    container_path = "/run/dbus"
    read_only      = true
  }

  devices {
    host_path      = var.serial_device
    container_path = var.serial_device
    permissions    = "rwm"
  }

  networks_advanced {
    name = docker_network.this.name
  }
}

# --- matter server -------------------------------------------------------

resource "docker_image" "matter" {
  name         = "ghcr.io/matter-js/matterjs-server:1.6.2"
  keep_locally = true
}

resource "docker_container" "matter" {
  name    = "matterjs-server"
  image   = docker_image.matter.image_id
  restart = "unless-stopped"

  network_mode = "host"
  userns_mode  = "host"

  # 950 is the matter account in nix/hosts/plop/default.nix; the image's 1000
  # is wim on plop.
  user = "950:950"

  read_only     = true
  security_opts = ["no-new-privileges:true"]

  capabilities {
    drop = ["ALL"]
  }

  volumes {
    host_path      = "/docker-volumes/homeassistant/matterjs-server"
    container_path = "/data"
  }
}
