variable "db_network" {
  type = string
}

variable "zitadel_org_id" {
  type = string
}

variable "host_port" {
  type = number
}

variable "tailscale_ip" {
  type        = string
  description = "The host's tailnet address, the only one the ports are published on."
}
