variable "db_network" {
  type = string
}

variable "tailscale_ip" {
  type        = string
  description = "plop's tailnet address. banki binds HERE and nowhere else: it has no login."
}

variable "host_port" {
  type = number
}

variable "kitchenowl_token" {
  type        = string
  sensitive   = true
  description = "A long-lived KitchenOwl token, from Settings > Sessions. Expenses are created as its user."
}

variable "kitchenowl_url" {
  type        = string
  description = "KitchenOwl's address on the internet."
}
