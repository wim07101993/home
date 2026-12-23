# Zitadel nextgen test environment

Zitadel nextgen on plop, under `*.nextgen.test.wvl.app`, to test production's Zitadel setup against it. Its own root
and its own state (`tofu_test_nextgen`): nothing here is in a production plan.

## What runs where

| Name                                                           | Runs                                          | File                                      |
|----------------------------------------------------------------|-----------------------------------------------|-------------------------------------------|
| `zitadel.nextgen.test.wvl.app`                                 | the nextgen server: its API, and the Console  | `plop.tf`, a module production can use    |
| `auth.nextgen.test.wvl.app`                                    | the login app, the issuer of the Home apps    | `plop.tf`, a module production can use    |
| `status.nextgen.test.wvl.app`                                  | gatus, watching this environment              | `plop.tf`, the module production uses too |
| `tasks.nextgen.test.wvl.app`                                   | donetick                                      | `plop.tf`, the module production uses too |
| `score.nextgen.test.wvl.app`, `score-api.nextgen.test.wvl.app` | score's web app and API                       | `plop.tf`, the module production uses too |
| `keuken.nextgen.test.wvl.app`                                  | kitchen owl, its photos in memory             | `plop.tf`, the module production uses too |
| `memo.nextgen.test.wvl.app`                                    | memos                                         | `plop.tf`, the module production uses too |
| `drive.nextgen.test.wvl.app`                                   | File Browser, one share, everything in memory | `plop.tf`, the module production uses too |

And around them:

| File                 | Holds                                                                                           |
|----------------------|-------------------------------------------------------------------------------------------------|
| `hosts.tf`           | every name above, from one domain                                                               |
| `nextgen-project.tf` | the Home project in nextgen: the apps' clients and secrets, and what nextgen cannot declare yet |
| `flows/`             | the login flow the Home project serves: nextgen's default, returning to the app                 |
| `traefik.tf`         | the traefik all names arrive at, with their certificates and routes                             |
| `providers.tf`       | the providers and the state backend                                                             |
| `env.sh`             | sets what tofu needs here: the state's passphrase and backend, plop's and bumba's addresses     |
| `bw-seed.sh`         | writes this environment's credentials into its own Bitwarden folder                             |
| `power.sh`           | turns the environment on and off                                                                |
| `variables.tf`       | the inputs: plop's and bumba's addresses, the image under test                                  |
| `outputs.tf`         | the Console's URL and admin, the issuer and the clients                                         |

gatus, donetick, score, kitchen owl, memo and File Browser sign in against nextgen. nextgen and each of them but File
Browser has its own database in this environment's postgres, a call of production's postgres module in `plop.tf`.

donetick and memo call nextgen's authorize, token and userinfo endpoints by their URLs, which nextgen serves. The others
read the issuer's openid-configuration first, which nextgen does not serve yet, and score's API also needs token
introspection (see `./nextgen-project.tf`). gatus, kitchen owl and File Browser do not even start until then; docker
restarts them.

All of it runs behind a traefik of its own on plop, which holds the Let's Encrypt certificates. The names resolve to
bumba through the `*` record at Namecheap; bumba's traefik passes `nextgen.test.wvl.app` and its subdomains through to
this one still encrypted (`tls_passthrough` in `../production/bumba.tf`), over the tailnet. So they are on the internet,
like production.

Every container, network and volume name starts with `zitadel-nextgen`, so nothing collides with what
`../production/plop.tf` runs on the same daemon. Data lives in named docker volumes, not under `/docker-volumes`: plop's
daemon remaps user namespaces, so a host directory would need a tmpfiles rule in `nix/hosts/plop`, and this environment
would leak into production config. `tofu destroy` removes the volumes with everything else.

## Once

### The provider

Version 4 of the zitadel provider, for nextgen, is on the `nextgen` branch and not on the registry. It builds against
a checkout of `zitadel/nextgen` next to it:

```bash
mkdir -p ~/source/zitadel && cd ~/source/zitadel
git clone https://github.com/zitadel/nextgen
git clone -b nextgen https://github.com/zitadel/terraform-provider-zitadel
(cd terraform-provider-zitadel && go build -o ~/.local/share/tofu-dev/zitadel/terraform-provider-zitadel .)

cat > ~/.local/share/tofu-dev/nextgen.tofurc <<EOF
provider_installation {
  dev_overrides {
    "registry.opentofu.org/zitadel/zitadel" = "$HOME/.local/share/tofu-dev/zitadel"
  }
  direct {}
}
EOF
```

`TF_CLI_CONFIG_FILE` points tofu at it. Set it per command, never `export` it: in a shell where it is exported,
production's tofu loads this build too, and fails on its v3-only `domain`, `port` and `system_api`. `tofu init` still
installs the registry's v3, and warns about the override; the override is what plans and applies.

### Production

The passthrough on bumba is production's: `tls_passthrough` in `../production/bumba.tf`, and bumba's allowlist entry for
plop:8443 in `nix/hosts/bumba/default.nix`. Both must be applied before this root, or the certificates fail: traefik
gets them with a TLS-ALPN-01 challenge, which arrives through that passthrough, and does not retry a failed one.

Check: `curl -sv https://zitadel.nextgen.test.wvl.app 2>&1 | grep -i "connected\|alert"` connects to bumba and is then
refused (nothing on plop answers yet).

## Apply

```bash
cd tofu/environments/test-nextgen
. ./env.sh                 # state passphrase, backend, TF_VAR_plop_addr, TF_VAR_bumba_addr
TF_CLI_CONFIG_FILE=~/.local/share/tofu-dev/nextgen.tofurc tofu init
TF_CLI_CONFIG_FILE=~/.local/share/tofu-dev/nextgen.tofurc tofu apply
```

`tofu apply` runs `nextgen:latest`; `-var nextgen_image=ghcr.io/zitadel/nextgen:<tag>` pins one.

The first apply waits for the certificates before it creates the Home project. The login image is built
on plop, so a change under `../../modules/services/zitadel-nextgen-login/source` rebuilds it there.

Then `tofu output console_url`, and sign in with `admin_email` and `tofu output -raw admin_password`, or with the
"test-nextgen console admin" item once `bw-seed.sh` has run (below). `issuer` and
`clients` are what an application would be configured with.

The postgres is published on plop's tailnet address, port 5433, for the `postgresql` provider that creates the apps'
databases, and for `psql`, which writes memo's sign-in into its database: the machine running tofu needs it.

### On and off

```bash
./power.sh off      # or on, or status
```

It stops or starts every container of this environment on plop, and keeps the data. While it is off, no
`*.nextgen.test.wvl.app` name answers. An apply starts the containers again.

### Bitwarden

Every credential of this environment is an item in its own folder, `tofu test-nextgen` (`TOFU_TEST_BW_FOLDER`
overrides it), never in production's:

```bash
. ./env.sh
export BW_SESSION="$(bw unlock --raw)"
bash bw-seed.sh
```

It writes the two inputs `env.sh` reads, the state passphrase and the backend's password, which have production's
values (the first run copies them from production's items), and the logins tofu generated: the Console admin, the
postgres superuser and File Browser's admin. A generated one is written once it is in state; run it again after an
apply that made or rotated one. From then on `env.sh` reads the inputs from that folder and prompts for nothing.

## Starting over

To start from an empty nextgen and an empty postgres, forget what lives in them, and replace both volumes:

```bash
rc=~/.local/share/tofu-dev/nextgen.tofurc
TF_CLI_CONFIG_FILE=$rc tofu state rm $(TF_CLI_CONFIG_FILE=$rc tofu state list | grep -E '^(zitadel_|module\.[a-z_]+\.postgresql_)')
TF_CLI_CONFIG_FILE=$rc tofu apply -replace=docker_volume.db -replace=module.nextgen.docker_volume.data
```

The apply creates the Home project anew, with a new id, and rebuilds the login image for it. The clients keep their ids
and secrets: those come from this root, not from nextgen. `prevent_destroy` on the databases is why they are forgotten
rather than destroyed.

## What does not carry over

`./nextgen-project.tf` lists what of production nextgen cannot express yet, and why: OpenID Connect, roles in tokens, API
applications and custom-scheme redirect URIs.
