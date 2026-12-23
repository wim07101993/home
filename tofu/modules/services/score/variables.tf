variable "name_prefix" {
  type        = string
  default     = ""
  description = "Put before the container and network names, so two environments can share a host."
}

variable "hosts" {
  type = object({
    web = list(string)
    api = string
  })
  description = "The names the web app is served on, the first being the one it signs in at, and the API's."
}

variable "oidc" {
  type = object({
    discovery_endpoint = string
    healthz_endpoint   = string
    introspection_url  = string
    user_info_url      = string
    web_client_id      = string
    native_client_id   = string
    api_client_id      = string
    project_id         = optional(string)
  })
  description = "The issuer's endpoints, the clients of the web app, the native apps and the API, and, when the issuer has one, the id of the project the roles are in."
}

variable "api_client_secret" {
  type        = string
  sensitive   = true
  description = "The API's secret for token introspection."
}

variable "db_network" {
  type = string
}

variable "api_host_port" {
  type        = number
  default     = null
  description = "Null publishes nothing."
}

variable "web_host_port" {
  type        = number
  default     = null
  description = "Null publishes nothing."
}

variable "tailscale_ip" {
  type        = string
  default     = null
  description = "The host's tailnet address, the only one the ports are published on."
}
