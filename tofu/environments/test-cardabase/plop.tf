# What runs on plop: the cardabase backend, from the shared module. Its
# database is in production's postgres on plop: ../production/plop.tf gives it
# the network below, and the module creates the database and role in the
# cluster.

data "docker_network" "db" {
  name = "db-test-cardabase"
}

module "cardabase" {
  source = "../../modules/services/cardabase"

  name_prefix = "test-cardabase-"
  host        = local.hosts.api
  oidc = {
    issuer    = local.issuer
    audiences = [zitadel_project.cardabase.id]
  }

  db_network = data.docker_network.db.name
}
