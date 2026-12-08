variable "host" {
  type        = string
  description = "The name the login is served on, and the issuer of the project's applications."
}

variable "project_id" {
  type        = string
  description = "The project this login signs in to."
}

variable "project_secret" {
  type        = string
  sensitive   = true
  description = "The secret the login manages var.project_id with."
}

variable "server_network" {
  type        = string
  description = "The nextgen server's network: ../zitadel-nextgen's network output."
}

variable "sdk_version" {
  type        = string
  default     = "latest"
  description = "The @zitadel/sdk-next version the login is built with. `latest` follows npm: a new release rebuilds the login at the next apply."
}
