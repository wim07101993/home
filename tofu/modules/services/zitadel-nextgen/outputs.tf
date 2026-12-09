output "traefik" {
  value = {
    network = docker_network.this.name
    routers = {
      nextgen = {
        rule    = "Host(`${var.host}`)"
        service = "nextgen"
      }
    }
    services = {
      nextgen = { loadBalancer = { servers = [{ url = "http://nextgen:8080" }] } }
    }
  }
}

output "network" {
  description = "Where the login app reaches the server, as http://nextgen:8080."
  value       = docker_network.this.name
}

output "container_id" {
  value = docker_container.this.id
}

output "operator_password" {
  value     = random_password.operator.result
  sensitive = true
}

output "operator_email" {
  value = var.operator.email
}
