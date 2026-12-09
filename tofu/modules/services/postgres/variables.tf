variable "name_prefix" {
  type        = string
  default     = ""
  description = "Put before the container and network names, so two environments can share a host."
}

variable "network_alias" {
  type        = string
  default     = "db"
  description = <<-EOT
    THE most important value in this module, and it is the same on both hosts.

    On bumba, zitadel-config.yaml sets `Database.postgres.Host: 'db'`. On mindy,
    memos and filebrowser resolve the same name. That is not the container name
    -- it is the network ALIAS compose adds for the service, and compose gave it
    for free. `docker_container` does not. Recreate without it and every
    dependent service loses its database.
  EOT
}

variable "host_port" {
  type = number
}

variable "superuser_password" {
  type        = string
  default     = null
  sensitive   = true
  description = "The postgres superuser's password, applied on every start. When null, it is whatever /docker-volumes/db/db_password.txt on the host held when the cluster was created."
}

variable "host_ip" {
  type        = string
  default     = null
  description = "The address host_port is published on. Every address of the host when null."
}

variable "clients" {
  type        = set(string)
  description = "The services that use this postgres. Each gets its own network to it, from the network_names output."
}

variable "data_volume" {
  type        = string
  default     = null
  description = "A docker volume for the cluster, instead of /docker-volumes/db/data on the host."
}
