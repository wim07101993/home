variable "image_tag" {
  type        = string
  description = "adguard/adguardhome tag. The root's adguard_version_this_apply decides it, so that plop and samson never move in the same apply."

  # The root reads a running instance's version back from the image's
  # org.opencontainers.image.version label and passes it here as a tag. Should
  # that label ever stop matching the tags, this fails the plan instead of the
  # pull.
  validation {
    condition     = can(regex("^v[0-9]+\\.[0-9]+\\.[0-9]+$", var.image_tag))
    error_message = "Not an AdGuard Home release tag (vX.Y.Z): ${var.image_tag}"
  }
}

variable "host_port" {
  type        = number
  description = "The UI. Also what to enter as the admin interface port in the setup wizard: the container side is fixed at 3000."
}

variable "router_addr" {
  type        = string
  description = "The LAN router. It knows the .home names, and which device has which address."
}

variable "dns_records" {
  type        = map(string)
  default     = {}
  description = "Names AdGuard Home answers itself, name => address. Ahead of the router, which is asked for the rest of .home."
}

variable "dns_port" {
  type        = number
  description = "Always 53 in practice: DHCP clients cannot be told another port."
}
