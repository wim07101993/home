variable "name_prefix" {
  type        = string
  default     = ""
  description = "Put before the container and network names, so two environments can share a host."
}

variable "host" {
  type        = string
  description = "The name memos is served on."
}

variable "db_network" {
  type = string
}

variable "host_port" {
  type        = number
  default     = null
  description = "Where memos is published on var.tailscale_ip, besides traefik. Not published when null."
}

variable "tailscale_ip" {
  type        = string
  default     = null
  description = "The host's tailnet address, the only one the ports are published on."
}

variable "oidc" {
  type = object({
    client_id     = string
    client_secret = string
    auth_url      = string
    token_url     = string
    user_info_url = string
    scopes        = optional(list(string), ["openid", "profile", "email"])
    # Which userinfo claims memos reads.
    field_mapping = object({
      identifier   = string
      display_name = optional(string, "")
      email        = optional(string, "")
      avatar_url   = optional(string, "")
    })
  })
  default     = null
  sensitive   = true
  description = "The provider memos signs in with, written into its database. Null leaves memos' sign-in to its own settings."
}

variable "db_address" {
  type = object({
    host = string
    port = number
  })
  default     = null
  description = "Where the machine running tofu reaches the postgres, with psql, to write var.oidc. Needed with it."
}
