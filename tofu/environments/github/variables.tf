variable "state_passphrase" {
  type        = string
  sensitive   = true
  description = "State encryption passphrase, the same one production uses. TF_VAR_state_passphrase."
}

variable "score_upload_key" {
  type = object({
    keystore       = string
    store_password = string
    key_alias      = string
    key_password   = string
  })
  sensitive   = true
  description = "Score's Android upload key: the keystore, base64, and what opens it. From its Bitwarden item (./readme.md, \"Bitwarden\"). TF_VAR_score_upload_key, as JSON."
}

variable "qr_code_generator_upload_key" {
  type = object({
    keystore       = string
    store_password = string
    key_alias      = string
    key_password   = string
  })
  sensitive   = true
  description = "QR code generator's Android upload key: the keystore, base64, and what opens it. From its Bitwarden item (./readme.md, \"Bitwarden\"). TF_VAR_qr_code_generator_upload_key, as JSON."
}
