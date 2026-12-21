variable "oidc" {
  type = object({
    discovery_url = string
    client_id     = string
    client_secret = string
  })
  sensitive   = true
  description = "Home Assistant's client, and the issuer's openid-configuration."
}

variable "serial_device" {
  type        = string
  default     = "/dev/ttyUSB0"
  description = <<-EOT
    The USB radio stick. Passed straight through.

    A FIXED PATH, which is not the same as a stable one: ttyUSB numbering is
    assigned in probe order, so adding a second USB serial device can renumber
    this and hand Home Assistant the wrong radio. /dev/serial/by-id/... is the
    stable spelling; changing to it is a separate, verifiable step and needs
    the actual id read off plop.
  EOT
}

variable "tailscale_ip" {
  type        = string
  description = <<-EOT
    plop's tailnet address.

    The `trusted_ips` CIDR that exempts a network from `block_login`. The
    OIDC redirect URIs, registered with the issuer, must use the same address.
  EOT
}

variable "host_port" {
  type = number
}

variable "coiot_port" {
  type = number
}
