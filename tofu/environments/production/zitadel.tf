# Production's Zitadel, on bumba (./bumba.tf runs the server): its orgs, and the
# mail it sends. The projects and apps registered in it are in
# ./zitadel-projects.tf.

# Organisations are NOT managed here, and that is the central decision of this
# whole rebuild.
#
# In zitadel, OIDC `sub` is the user id, and users belong to the ORG, not to a
# project. Verified 2026-09-17: memos stores that sub as the account's
# username. Recreating users would therefore hand every family member a fresh,
# empty memos account -- and the same class of breakage in immich, filebrowser
# and kitchen-owl, silently.
#
# So: orgs and users are left exactly as they are. Only projects, roles,
# applications and user grants are rebuilt. Nothing a user's identity depends
# on is touched, which is also why passkeys, passwords and MFA survive.
#
# The ORGS THEMSELVES are adopted (2026-09-22); their CONTENTS still are not.
# Users, grants, passkeys and MFA remain untouched -- only the org object is in
# state, so that every resource in this estate is managed rather than some being
# literals for historical reasons.
#
# `prevent_destroy` on both, for the reason in the paragraph above: destroying
# `Home` would take every account with it. That is the same protection the
# databases carry, and the same argument -- "tofu could delete it" is true of
# everything here, and is answered by prevent_destroy rather than by refusing to
# manage the resource.
#
# `admins` is deliberately unset. It is Optional, and setting it would put tofu
# in charge of who owns the org -- which IS org contents, and is exactly what
# this module does not touch.

# Instance-owned. Holds the ZITADEL project, its Management/Admin/Auth APIs and
# the Console. Adopted so it is visible in state, never modified.
resource "zitadel_org" "zitadel" {
  name = "Zitadel"

  depends_on = [module.zitadel_server]

  lifecycle {
    prevent_destroy = true
  }
}

resource "zitadel_org" "home" {
  name = "Home"

  depends_on = [module.zitadel_server]

  lifecycle {
    prevent_destroy = true
  }
}

# `dev` (364673665767309316) is being REMOVED, not rebuilt -- it held a duplicate
# score project whose apps pointed at localhost. Deleting an org is not something
# tofu should do to a thing it does not manage, so it goes by hand in the console
# once nothing references it. It is deliberately NOT adopted above: a resource
# whose purpose is to disappear does not belong in state.

# --- test environments -------------------------------------------------------

# ../test-cardabase signs in here, in an org of its own. This root makes only
# the org and the key that root manages it with; the project, its apps and its
# users are that root's. The key's user is ORG_OWNER of this org and of no
# other, so the test root cannot touch Home. No prevent_destroy: it holds
# nothing but test accounts.
resource "zitadel_org" "test_cardabase" {
  name = "Cardabase test"

  depends_on = [module.zitadel_server]
}

resource "zitadel_machine_user" "test_cardabase_tofu" {
  org_id      = zitadel_org.test_cardabase.id
  user_name   = "tofu"
  name        = "tofu"
  description = "tofu/environments/test-cardabase"
}

resource "zitadel_org_member" "test_cardabase_tofu" {
  org_id  = zitadel_org.test_cardabase.id
  user_id = zitadel_machine_user.test_cardabase_tofu.id
  roles   = ["ORG_OWNER"]
}

resource "zitadel_machine_key" "test_cardabase_tofu" {
  org_id   = zitadel_org.test_cardabase.id
  user_id  = zitadel_machine_user.test_cardabase_tofu.id
  key_type = "KEY_TYPE_JSON"
}

output "test_cardabase_zitadel_org_id" {
  description = "For ../test-cardabase: the org it manages."
  value       = zitadel_org.test_cardabase.id
}

output "test_cardabase_zitadel_key" {
  description = "For ../test-cardabase: the JSON key it signs in to Zitadel with, as the org's owner."
  value       = zitadel_machine_key.test_cardabase_tofu.key_details
  sensitive   = true
}

# --- instance settings -------------------------------------------------------

# Without validate_org_domains, an org owner can add any domain unproven, which
# renames the users of other orgs whose username ends in it
# (GHSA-2xh6-jqcg-mh5j). An org with domain settings of its own ignores these.
resource "zitadel_default_domain_policy" "default" {
  validate_org_domains = true

  # Login names without the org's domain behind them. FileBrowser and Home
  # Assistant know their users by login name, so changing this breaks both.
  user_login_must_be_domain = false

  # Mail is sent from mail.wvl.app, which is not a domain of the instance.
  smtp_sender_address_matches_instance_domain = false

  depends_on = [module.zitadel_server]
}

# These three orgs have domain settings of their own. Changing
# user_login_must_be_domain, or destroying one of these, can rewrite the
# username of every user in the org: turning it off for Home on 2026-12-23
# renamed all 25 to <name>@home.auth.wvl.app.
#
# The import blocks adopt what was set in the console; they can go once applied.
resource "zitadel_domain_policy" "zitadel" {
  org_id                                      = zitadel_org.zitadel.id
  user_login_must_be_domain                   = true
  validate_org_domains                        = true
  smtp_sender_address_matches_instance_domain = false

  lifecycle {
    prevent_destroy = true
  }
}

import {
  to = zitadel_domain_policy.zitadel
  id = zitadel_org.zitadel.id
}

resource "zitadel_domain_policy" "home" {
  org_id                                      = zitadel_org.home.id
  user_login_must_be_domain                   = false
  validate_org_domains                        = true
  smtp_sender_address_matches_instance_domain = false

  lifecycle {
    prevent_destroy = true
  }
}

import {
  to = zitadel_domain_policy.home
  id = zitadel_org.home.id
}

resource "zitadel_domain_policy" "test_cardabase" {
  org_id                                      = zitadel_org.test_cardabase.id
  user_login_must_be_domain                   = true
  validate_org_domains                        = true
  smtp_sender_address_matches_instance_domain = false
}

import {
  to = zitadel_domain_policy.test_cardabase
  id = zitadel_org.test_cardabase.id
}

# No organisations made by strangers at /ui/login/register/org
# (GHSA-mvhg-4765-h2p5).
resource "zitadel_instance_restrictions" "default" {
  disallow_public_org_registration = true

  depends_on = [module.zitadel_server]
}

import {
  to = zitadel_instance_restrictions.default
  id = "default"
}

# --- mail ------------------------------------------------------------------

resource "random_password" "zitadel_smtp" {
  length = 32

  # SASL PLAIN, and the value is written into zitadel's config. Alphanumeric
  # avoids a class of quoting bugs for no real loss of entropy at this length.
  special = false
}

resource "mailgun_domain_credential" "zitadel_smtp" {
  domain = "mail.wvl.app"

  # `auth`, and LOAD-BEARING. zitadel_email_provider_smtp.mailgun below sends
  # as auth@mail.wvl.app and its `user` is derived from this login, so changing
  # it changes the SMTP username -- an update that Zitadel drops without an
  # error, which makes it effectively unappliable.
  login    = "auth"
  password = random_password.zitadel_smtp.result
  region   = "eu" # must match the SMTP host below
}

resource "zitadel_email_provider_smtp" "mailgun" {
  description = "mailgun"
  host        = "smtp.eu.mailgun.org:587"
  tls         = true
  user        = "${mailgun_domain_credential.zitadel_smtp.login}@${mailgun_domain_credential.zitadel_smtp.domain}"
  password    = random_password.zitadel_smtp.result

  sender_address   = "auth@mail.wvl.app"
  sender_name      = "auth@mail.wvl.app"
  reply_to_address = "wim@wvl.app"

  depends_on = [module.zitadel_server]
}
