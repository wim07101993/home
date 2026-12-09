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

output "test_user" {
  description = "Signs in to the app, with test_user_password."
  value       = zitadel_human_user.test.preferred_login_name
}

output "test_user_password" {
  value     = random_password.test_user.result
  sensitive = true
}
