variable "state_passphrase" {
  type        = string
  sensitive   = true
  description = "State encryption passphrase, the same one production uses. TF_VAR_state_passphrase."
}

variable "plop_addr" {
  type        = string
  description = "plop's TAILNET address: for the docker and postgresql providers, and where this environment's traefik is published. env.sh sets TF_VAR_plop_addr."
}

variable "bumba_addr" {
  type        = string
  description = "bumba's TAILNET address, where *.cardabase.test.wvl.app arrives from. env.sh sets TF_VAR_bumba_addr."
}

variable "plop_pg_superuser_password" {
  type        = string
  sensitive   = true
  description = "The superuser of production's postgres on plop: production's plop_pg_superuser_password output. TF_VAR_plop_pg_superuser_password."
}

variable "zitadel_org_id" {
  type        = string
  description = "The org this environment manages in production's Zitadel: production's test_cardabase_zitadel_org_id output. TF_VAR_zitadel_org_id."
}

variable "zitadel_key" {
  type        = string
  sensitive   = true
  description = "The JSON key of that org's owner: production's test_cardabase_zitadel_key output. TF_VAR_zitadel_key."
}
