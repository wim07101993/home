# Production

Everything that runs on bumba, mindy, plop and samson for daily use: one root, one state (postgres schema `tofu_infra`
on bumba), one file per server. Run everything below from this directory: `cd tofu/environments/production`.

## Prerequisits

- Tofu cli
- Bitwarden cli
- Tailscale vpn

## Deploy

### Setup env

Secrets are kept in Bitwarden. Tofu will require some secrets, so there are 2 scripts which can help to initialise the
environment: 

1. Unlock Bitwarden vault: `bw unlock`
2. Set Bitwarden session: `export BW_SESSION=<session value from bitwarden>`
3. Set up environment: `source env.sh`

### Actually deploy

1. Let tofu plan the changes: `tofu plan`
2. Validate the plan
3. Apply the plan: `tofu apply`

If any secrets were added/modified, also run `./bw-seed.sh` to ensure they are stored in Bitwarden as well. When adding
secrets, it is necessary to add those in the `bw-seed.sh` script as well.

### Daily apply

Every day at 05:30 Brussels time, the Forgejo mirror applies this root by itself (`.forgejo/workflows/tofu-apply.yml`,
on plop's runner). It applies the commit the hosts run after their 04:45 NixOS update. It refuses plans that replace or
destroy anything other than a container or image, or that replace a postgres, or both AdGuard Homes. Those wait for a
manual apply. ntfy's alerts topic reports every apply and every refusal. A new secret also needs a Forgejo secret of
the same name (upper case) on the mirror, and a line in the workflow.