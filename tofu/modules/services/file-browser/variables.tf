variable "name_prefix" {
  type        = string
  default     = ""
  description = "Put before the container and network names, so two environments can share a host."
}

variable "host" {
  type        = string
  description = "The name File Browser is served on."
}

variable "oidc" {
  type = object({
    issuer_url    = string
    client_id     = string
    client_secret = optional(string)
  })
  description = "File Browser's client, and the issuer it signs in at."
}

# Members of this group in the `groups` claim are made admin. Unlike scopes,
# this IS re-applied on every login, for existing users too.
variable "oidc_admin_group" {
  type    = string
  default = "fb_admins"
}

# Permissions granted to a NEWLY CREATED user, and only then. updatePermissions
# returns early on `user.Version >= 1`, so this never reaches an existing
# account -- change those in the admin UI, or delete the user and let OIDC
# recreate it.
#
# `share` is off because share links are public URLs to family documents, and
# `api` because nothing here needs programmatic access.
variable "user_permissions" {
  type = object({
    api      = bool
    admin    = bool
    share    = bool
    realtime = bool
  })
  default = {
    api      = false
    admin    = false
    share    = false
    realtime = false
  }
}

# What a user may do in a share, set on every source. Applied only to a user's
# source that has no permissions yet: a new user, or a source newly enabled for
# an existing one. Existing accounts keep theirs -- change those in the admin UI.
variable "file_permissions" {
  type = object({
    view     = bool
    download = bool
    modify   = bool
    delete   = bool
    create   = bool
  })
  default = {
    view     = true
    download = true
    modify   = true
    delete   = true
    create   = true
  }
}

variable "host_port" {
  type        = number
  default     = null
  description = "Where File Browser is published on var.tailscale_ip, besides traefik. Not published when null."
}

variable "tailscale_ip" {
  type        = string
  default     = null
  description = "The host's tailnet address, the only one the ports are published on."
}

variable "shares" {
  type = list(object({
    dir             = string
    name            = string
    default_enabled = bool
    read_only       = bool
    source          = optional(string)
  }))
  description = "The folders File Browser serves, each from a host directory, or from memory when source is null."
}

variable "data_path" {
  type        = string
  default     = null
  description = "Where File Browser keeps its database of users and shares on the host. Null keeps it in memory."
}

variable "host_account" {
  type = object({
    user   = string
    groups = list(string)
  })
  default     = null
  description = "A host account to run as, so the shares' files are that account's on the host. Null runs as the image's user."
}
