output "server_url" {
  description = "What the app is given as the server's url."
  value       = "https://${local.hosts.api}"
}

output "issuer" {
  description = "What the app is given as the issuer."
  value       = local.issuer
}

output "client_id" {
  description = "What the app is given as the client id."
  # The provider marks every client id sensitive; a public client's is not.
  value = nonsensitive(zitadel_application_oidc.app.client_id)
}
