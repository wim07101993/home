variable "host" {
  type        = string
  description = "Which host's config directory to upload: `bumba` or `mindy`. The YAML lives in this module, beside the container it configures, one directory per host."

  validation {
    condition     = contains(["bumba", "mindy"], var.host)
    error_message = "host must be bumba or mindy -- there must be a matching directory in this module."
  }
}

variable "container_name" {
  type        = string
  description = "bumba calls it reverse-proxy, mindy calls it traefik. Kept per host so a cutover does not also rename things."
}

variable "routing" {
  type = list(object({
    network = optional(string)
    routers = map(object({
      rule        = string
      service     = string
      middlewares = optional(list(string), [])
    }))
    services = map(object({
      loadBalancer = object({
        servers = list(object({ url = string }))
      })
    }))
    middlewares = optional(map(object({
      buffering = optional(object({ maxRequestBodyBytes = number }))
      headers   = optional(object({ customResponseHeaders = map(string) }))
    })), {})
  }))
  default     = []
  description = "Per-service traefik fragments, from each service's `traefik` output. `network` is the service's own network, which traefik joins; a service on another host has none."
}

variable "dashboard_host" {
  type = string
}

variable "http_port" {
  type = number
}

variable "https_port" {
  type        = number
  default     = null
  description = "Unset for a traefik that serves only plain HTTP, behind another one."
}

variable "listen_address" {
  type        = string
  default     = null
  description = "The host address the ports are published on. Unset: every IPv4 and IPv6 address."
}

variable "tls_passthrough" {
  type = map(object({
    host_regexp = string
    address     = string
  }))
  default     = {}
  description = "HTTPS for these hosts, still encrypted, to another traefik at `address` (host:port), which has their certificates. The client's address goes along in a PROXY protocol v2 header."
}
