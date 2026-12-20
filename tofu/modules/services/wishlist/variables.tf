variable "host" {
  type        = string
  description = "The name Wishlist is served on."
}

variable "oidc" {
  type = object({
    issuer_url    = string
    client_id     = string
    client_secret = string
  })
  sensitive   = true
  description = "Wishlist's client, and the issuer it signs in at."
}

variable "data_path" {
  type        = string
  description = "Where Wishlist's database (data/) and uploaded images (uploads/) are kept on the host."
}
