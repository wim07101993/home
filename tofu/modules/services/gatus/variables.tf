variable "name_prefix" {
  type        = string
  default     = ""
  description = "Put before the container and network names, so two environments can share a host."
}

variable "host" {
  type        = string
  description = "The name the dashboard is served on."
}

variable "config" {
  type        = string
  description = <<-EOT
    gatus's config.yaml: what it watches, and where it sends alerts. Secrets
    stay out of it: it refers to them as $${GATUS_OIDC_CLIENT_ID} and the other
    variables this module sets from var.oidc, var.smtp and var.ntfy.
  EOT
}

variable "oidc" {
  type = object({
    client_id     = string
    client_secret = string
  })
  sensitive   = true
  description = "gatus's client at the issuer var.config names."
}

variable "must_run" {
  type        = bool
  default     = true
  description = "False where gatus cannot start yet, so an apply does not wait for it."
}

variable "data_path" {
  type        = string
  default     = null
  description = <<-EOT
    Holds the SQLite database: check results, uptime and past events. Null
    mounts nothing, for a config that keeps them in memory.

    Create it before the first apply:

      ssh wim@<bumba> sudo install -d -o 165536 -g 165536 /docker-volumes/gatus/data

    Less load-bearing than the same note on other modules: the gatus image is
    FROM scratch with no USER, so it runs as root and can write the root-owned
    directory docker would create for a missing bind source. Created explicitly
    anyway, so the path is deliberate rather than a side effect.
  EOT
}

variable "tailscale_ip" {
  type        = string
  default     = null
  description = <<-EOT
    Host address to publish the dashboard on, as an out-of-band route.

    Bound to bumba's tailscale address rather than 0.0.0.0 on purpose. A status
    page reachable only through traefik tells you nothing when traefik is what
    broke -- and that is not hypothetical, since every route on this host is in
    one file that replaces the container when it changes. Binding it publicly
    instead would put a second, unauthenticated front door on the box.
  EOT
}

variable "host_port" {
  type        = number
  default     = null
  description = "Null publishes nothing."
}

variable "smtp" {
  type = object({
    username = string
    password = string
  })
  default     = null
  sensitive   = true
  description = "The mail account var.config's email alerts send with. Null where it sends none."
}

variable "ntfy" {
  type = object({
    url     = string
    topic   = string
    network = string
  })
  default     = null
  description = "Where alerts are pushed to the phone: ../ntfy's gatus output. Null where it pushes none."
}

variable "ntfy_token" {
  type      = string
  default   = null
  sensitive = true
}
