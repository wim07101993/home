output "console_url" {
  value = "https://${local.hosts.server}/ui/console"
}

output "admin_email" {
  description = "Signs in to the Console; a platform operator, so it administers the Home project too."
  value       = module.nextgen.operator_email
}

output "admin_password" {
  value     = module.nextgen.operator_password
  sensitive = true
}

output "issuer" {
  description = "The Home project's issuer, through the login app's proxy (ADR 081, 2026-11-25 amendment)."
  value       = local.issuer
}

output "clients" {
  description = "Client id of each declared client, and the secret of a confidential one."
  sensitive   = true
  value = {
    for id, client in local.clients : id => merge(
      { client_id = id },
      client.type == "confidential" ? { client_secret = random_password.client_secret[id].result } : {},
    )
  }
}
