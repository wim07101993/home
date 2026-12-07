resource "hcloud_firewall" "default" {
  name = "durin"

  // allow ping
  rule {
    direction  = "in"
    protocol   = "icmp"
    source_ips = ["0.0.0.0/0", "::/0"]
  }
  // allow tailscale's direct connections; without it some peers stay on a relay
  rule {
    direction  = "in"
    port       = "41641"
    protocol   = "udp"
    source_ips = ["0.0.0.0/0", "::/0"]
  }
  // allow https traffic
  rule {
    direction  = "in"
    port       = "443"
    protocol   = "tcp"
    source_ips = ["0.0.0.0/0", "::/0"]
  }
  // allow http traffic
  rule {
    direction  = "in"
    port       = "80"
    protocol   = "tcp"
    source_ips = ["0.0.0.0/0", "::/0"]
  }

  lifecycle {
    prevent_destroy = true
  }
}

// mindy's sites come in through bumba, over the private network, which this
// does not filter. Its published ports bypass the host's own firewall, so this
// is what keeps them off the internet.
resource "hcloud_firewall" "mindy" {
  name = "mindy"

  // allow ping
  rule {
    direction  = "in"
    protocol   = "icmp"
    source_ips = ["0.0.0.0/0", "::/0"]
  }
  // allow tailscale's direct connections; without it some peers stay on a relay
  rule {
    direction  = "in"
    port       = "41641"
    protocol   = "udp"
    source_ips = ["0.0.0.0/0", "::/0"]
  }
}
