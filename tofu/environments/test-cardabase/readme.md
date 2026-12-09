# cardabase test environment

The cardabase backend ([cardabase-app](https://github.com/wim07101993/cardabase-app), `backend/`) on plop, under
`*.cardabase.test.wvl.app`, for the app to sync against before production has one. It signs in at production's Zitadel,
in an org of its own, and keeps its cards in a database of its own in production's postgres on plop. Its own root and
its own state (`tofu_test_cardabase`): nothing here is in a production plan.

## What runs where

| Name                         | Runs                  | File                                          |
|------------------------------|-----------------------|-----------------------------------------------|
| `api.cardabase.test.wvl.app` | the cardabase backend | `plop.tf`, `../../modules/services/cardabase` |

And around it:

| File           | Holds                                                                                                            |
|----------------|------------------------------------------------------------------------------------------------------------------|
| `hosts.tf`     | every name above, from one domain, and the issuer                                                                |
| `zitadel.tf`   | the cardabase project in this environment's org: the app's client, and a test user granted the project           |
| `traefik.tf`   | the traefik the names arrive at, with their certificates and routes                                              |
| `providers.tf` | the providers and the state backend                                                                              |
| `env.sh`       | sets what tofu needs here: the state's passphrase and backend, production's inputs, plop's and bumba's addresses |
| `bw-seed.sh`   | writes this environment's credentials into its own Bitwarden folder                                              |
| `variables.tf` | the inputs                                                                                                       |
| `outputs.tf`   | what the app is configured with, and the test user                                                               |

What it uses of production, and where production makes it:

| What                                                           | In production                     |
|----------------------------------------------------------------|-----------------------------------|
| the org `Cardabase test`, and the key of its owner, `tofu`     | `zitadel.tf`                      |
| the network `db-test-cardabase` to its postgres on plop        | `plop.tf`, `module.plop_postgres` |
| port 8444 on plop's tailnet address, for this traefik          | `plop.tf`, `plop_ports`           |
| the passthrough of `cardabase.test.wvl.app` and its subdomains | `bumba.tf`, `tls_passthrough`     |
| bumba's traefik reaching plop:8444                             | `nix/hosts/bumba/default.nix`     |

The key's user owns that org and nothing else, so this root cannot change Home or anything else in production's Zitadel.
In postgres it is the superuser, as production's roots are: the database and role it creates are
`test_cardabase_cardabase`, the module's names with this environment's prefix, so they never collide with a production
cardabase in the same cluster.

The names resolve to bumba through the `*` record at Namecheap. bumba's traefik passes `cardabase.test.wvl.app` and its
subdomains through to this environment's traefik on plop:8444 still encrypted, over the tailnet. This traefik gets the
Let's Encrypt certificates itself, with a TLS-ALPN-01 challenge through that passthrough.

Every container, network and volume name starts with `test-cardabase`, so nothing collides with what production or
another test environment runs on the same daemon.

## Once

### Production

All of production's part must be in place before this root is applied: traefik gets the certificate through the
passthrough, and does not retry a failed challenge.

1. bumba's allowlist entry for plop:8444: the nightly switch, or `nix/update-hosts.sh`.
2. In `../production`, the passthrough, the network and the org:

   ```bash
   tofu apply -target=module.reverse_proxy_bumba -target=module.plop_postgres -target=zitadel_machine_key.test_cardabase_tofu -target=zitadel_org_member.test_cardabase_tofu
   ```

   Adding the network to plop's postgres replaces its container: banki is without its database for as long as that
   takes.

Check: `curl -sv https://api.cardabase.test.wvl.app 2>&1 | grep -i "connected\|alert"` connects to bumba and is then
refused (nothing listens on plop:8444 yet).

### Bitwarden

Every credential of this environment is an item in its own folder, `tofu test-cardabase`
(`TOFU_TEST_CARDABASE_BW_FOLDER` overrides it), never in production's. The first time, production's `env.sh` gives
`bw-seed.sh` what it needs to read production's outputs:

```bash
cd tofu/environments/production
export BW_SESSION="$(bw unlock --raw)"
. ./env.sh
cd ../test-cardabase
bash bw-seed.sh
```

It copies the inputs `env.sh` reads: the state passphrase and the backend's password from production's items, and the
plop postgres superuser, the org id and the org owner's key from production's outputs. Run it again after production
replaces the key. After an apply it also writes the test user, from this root's state. From then on `env.sh` reads
everything from that folder and prompts for nothing.

## Apply

```bash
cd tofu/environments/test-cardabase
. ./env.sh
tofu init
tofu apply
```

The backend's image is the one `../../modules/services/cardabase` pins: a release of cardabase-app's backend, published
to Docker Hub by its `release-backend.yaml`.

Then, in the app, add a server with:

- the server's url: `tofu output server_url`
- the issuer: `tofu output issuer`
- the client id: `tofu output client_id`

and sign in as `tofu output test_user`, with `tofu output -raw test_user_password` or the "test-cardabase test user"
item. Only users granted the project sign in: everyone who can, shares the same cards. Others in the org get a grant
on the `cardabase` project, with the role `user`.

## Taking it down

The module's database has `prevent_destroy`, as every service's has. Forget it and its role first, destroy the rest,
and drop both in production's postgres on plop by hand:

```bash
tofu state rm module.cardabase.postgresql_database.this module.cardabase.postgresql_role.this
tofu destroy
psql "host=$PLOP_ADDR user=postgres dbname=postgres sslmode=disable" \
  -c 'DROP DATABASE test_cardabase_cardabase' -c 'DROP ROLE test_cardabase_cardabase'
```

The org stays in production's Zitadel, with nothing in it but the key's user, until `../production/zitadel.tf` drops it.
