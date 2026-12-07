resource "hcloud_network" "private" {
  name     = "private"
  ip_range = "10.10.0.0/16"
}

resource "hcloud_network_subnet" "private" {
  network_id   = hcloud_network.private.id
  type         = "cloud"
  network_zone = "eu-central"
  ip_range     = "10.10.0.0/24"
}

resource "hcloud_server_network" "bumba" {
  server_id = hcloud_server.bumba.id
  subnet_id = hcloud_network_subnet.private.id
  ip        = "10.10.0.2"
}

resource "hcloud_server_network" "mindy" {
  server_id = hcloud_server.mindy.id
  subnet_id = hcloud_network_subnet.private.id
  ip        = "10.10.0.3"
}
