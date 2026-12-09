variable "name_prefix" {
  type        = string
  default     = ""
  description = "Put before the container and network names, so two environments can share a host."
}

variable "host" {
  type        = string
  description = "The name KitchenOwl is served on."
}

variable "oidc" {
  type = object({
    issuer_url    = string
    client_id     = string
    client_secret = string
  })
  sensitive   = true
  description = "KitchenOwl's client, and the issuer it signs in at."
}

variable "db_network" {
  type = string
}

variable "data_path" {
  type        = string
  default     = null
  description = "Where the uploaded photos of recipes and households are kept on the host. Null keeps them in memory."
}
