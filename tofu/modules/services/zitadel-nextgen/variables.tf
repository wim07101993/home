variable "image" {
  type        = string
  description = "The nextgen image. Each apply pulls it again when its tag has moved."
}

variable "host" {
  type        = string
  description = "The name the server is served on: its API, and the Console."
}

variable "db_network" {
  type        = string
  description = "The network to the postgres the postgresql provider creates the database in. The server reaches it as `db`."
}

variable "operator" {
  type = object({
    id    = string
    team  = string
    email = string
  })
  description = <<-EOT
    The deployment's first admin: a user of the platform project, and an
    operator, so the Console administers every project with it -- including
    ones tofu creates with no owner.
  EOT
}
