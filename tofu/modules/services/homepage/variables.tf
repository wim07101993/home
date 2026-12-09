variable "host" {
  type        = string
  description = "The name homepage is served on."
}

variable "config_dir" {
  type        = string
  description = "homepage's config: its links, widgets and settings. Every file in it is uploaded to /app/config."
}

variable "host_port" {
  type = number
}

variable "tailscale_ip" {
  type        = string
  description = "The host's tailnet address, the only one the ports are published on."
}
