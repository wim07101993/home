variable "name_prefix" {
  type        = string
  default     = ""
  description = "Put before the container and network names, so two environments can share a host."
}

variable "hosts" {
  type        = list(string)
  description = "The names donetick is served on. The first is the one it calls itself."
}

variable "oidc" {
  type = object({
    client_id     = string
    auth_url      = string
    token_url     = string
    user_info_url = string
    # Sent whether the client has one or not: see selfhosted.yaml.tftpl.
    client_secret = optional(string, "none-pkce-instead")
  })
  description = "donetick's client and the issuer's endpoints it signs in with."
}

variable "db_network" {
  type = string
}
