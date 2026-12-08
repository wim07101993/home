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
