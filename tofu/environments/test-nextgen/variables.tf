variable "state_passphrase" {
  type        = string
  sensitive   = true
  description = "State encryption passphrase, the same one production uses. TF_VAR_state_passphrase."
}

variable "plop_addr" {
  type        = string
  description = "plop's TAILNET address: for the docker provider, and where this environment's traefik is published. env.sh sets TF_VAR_plop_addr."
}

variable "bumba_addr" {
  type        = string
  description = "bumba's TAILNET address, where *.nextgen.test.wvl.app arrives from. env.sh sets TF_VAR_bumba_addr."
}

variable "nextgen_image" {
  type        = string
  default     = "ghcr.io/zitadel/nextgen:latest"
  description = "The Zitadel nextgen image under test. Each apply pulls it again when its tag has moved."
}
