variable "tailscale_ip" {
  type        = string
  description = "plop's tailnet address: the host in APP_URL. One of the OIDC redirect URIs, registered with the issuer, must use it too."
}

variable "host_port" {
  type = number
}

variable "oidc" {
  type = object({
    issuer_url    = string
    client_id     = string
    client_secret = string
  })
  sensitive   = true
  description = "arcane's client, and the issuer it signs in at."
}
