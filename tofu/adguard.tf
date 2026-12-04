# What both AdGuard Home instances share: plop's and samson's, which the router
# hands out side by side. Clients use either, so they must answer alike.
locals {
  adguard = {
    router_addr = "10.0.0.1"
    dns_records = {
      "mindy.home" = var.mindy_addr
      "bumba.home" = var.bumba_addr
    }
  }
}

# The version both instances end up on. Never both in one apply: see
# adguard_version_this_apply.
# renovate: datasource=docker depName=adguard/adguardhome
variable "adguard_version" {
  type        = string
  default     = "v1.0.1"
  description = "The AdGuard Home image tag both instances move to, one apply per instance."
}

data "docker_containers" "plop" {
  provider = docker.plop
}

data "docker_containers" "samson" {
  provider = docker.samson
}

locals {
  # What each instance runs now, from the image's own version label. null where
  # no adguard-home container is running.
  adguard_running_version = {
    for host, listing in {
      plop   = data.docker_containers.plop
      samson = data.docker_containers.samson
    } :
    host => one([
      for container in listing.containers : try(container.labels["org.opencontainers.image.version"], null)
      if contains(container.names, "/adguard-home")
    ])
  }

  # A new version replaces the container, and both hosts resolve through these
  # two. Replacing both in one apply took the house's DNS down on 2026-12-04, and
  # with it every image pull that would have brought them back: tofu destroys a
  # container before the new image is pulled, whatever create_before_destroy is
  # set on the image.
  #
  # So plop moves first, and samson follows once plop runs the new version: one
  # apply replaces at most one of them, and a version bump takes two applies.
  # An instance that is not running is deployed straight away, unless that would
  # move the other one in the same apply.
  adguard_version_this_apply = {
    plop = (
      local.adguard_running_version.plop == null ||
      local.adguard_running_version.samson == local.adguard_running_version.plop
    ) ? var.adguard_version : local.adguard_running_version.plop

    samson = (
      local.adguard_running_version.plop == null
      ? coalesce(local.adguard_running_version.samson, var.adguard_version)
      : local.adguard_running_version.plop
    )
  }
}

check "adguard_rollout" {
  assert {
    condition     = alltrue([for version in values(local.adguard_version_this_apply) : version == var.adguard_version])
    error_message = "This apply puts AdGuard Home at ${jsonencode(local.adguard_version_this_apply)}: one instance per apply. Apply again to move the other to ${var.adguard_version}."
  }
}
