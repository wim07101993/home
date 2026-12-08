variable "host" {
  type        = string
  description = "The name memos is served on."
}

variable "db_network" {
  type = string
}

variable "host_port" {
  type = number
}

variable "tailscale_ip" {
  type        = string
  description = "The host's tailnet address, the only one the ports are published on."
}
