variable "name_prefix" {
  type        = string
  default     = ""
  description = "Put before the container and network names, so two environments can share a host, and before the database and role names, with _ for -, so they can share a cluster."
}

variable "host" {
  type        = string
  description = "The name the backend is served on."
}

variable "oidc" {
  type = object({
    issuer    = string
    audiences = list(string)
  })
  description = "The issuer whose access tokens the backend takes, and the audiences one must carry: in Zitadel, the project's id."
}

variable "db_network" {
  type = string
}
