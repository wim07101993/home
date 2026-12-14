# GitHub Actions secrets and variables

The secrets and variables the app repositories' workflows build and release with, written straight into each repository.
Its own root and its own state (`tofu_github`): the daily apply of `../production` does not apply it, and needs no
Google or GitHub credential. Apply it by hand.

Each value comes from one of three places:

- **made here**: a Google Play service account per app, in Google Cloud, and its JSON key;
- **made in `../production`**: read from its outputs, through its state;
- **the vault**: what no provider can make, copied from Bitwarden.

| App               | Repository                                                                        | File                   |
|-------------------|-----------------------------------------------------------------------------------|------------------------|
| Score             | [wim07101993/score](https://github.com/wim07101993/score)                         | `score.tf`             |
| QR code generator | [wim07101993/qr_code_generator](https://github.com/wim07101993/qr_code_generator) | `qr_code_generator.tf` |

| Repository          | Name                     | Kind     | From                                                   |
|---------------------|--------------------------|----------|--------------------------------------------------------|
| `score`             | `PLAY_STORE_CONFIG_JSON` | secret   | made here: service account `score-play-publisher`      |
| `score`             | `FRONTEND_PROD_CONFIG`   | variable | `../production`, output `score_frontend_config`        |
| `score`             | `PLAY_STORE_UPLOAD_KEY`, `KEYSTORE_PASSWORD`, `KEYSTORE_KEY_ALIAS`, `KEYSTORE_KEY_PASSWORD` | secrets | the vault: `TF_VAR_score_upload_key` |
| `qr_code_generator` | `PLAY_STORE_CONFIG_JSON` | secret   | made here: service account `fastlane`, adopted         |
| `qr_code_generator` | `PLAY_STORE_UPLOAD_KEY`, `KEYSTORE_PASSWORD`, `KEYSTORE_KEY_ALIAS`, `KEYSTORE_KEY_PASSWORD` | secrets | the vault: `TF_VAR_qr_code_generator_upload_key` |

And around it:

| File           | Holds                                                                               |
|----------------|-------------------------------------------------------------------------------------|
| `providers.tf` | the providers, the state backend, the project and the API every app calls           |
| `env.sh`       | sets what tofu needs here, from production's Bitwarden items, and bumba's address   |
| `variables.tf` | the inputs                                                                          |

The service accounts' keys are in state, which is encrypted as production's is. They are nowhere else: not on disk, not
in Bitwarden. A lost key is replaced, not recovered.

A value from `../production` follows it on the next apply here, not on production's: an apply there that changes one
leaves the repository on the old value until this root is applied too.

## Prerequisites

- Tofu cli
- Tailscale vpn, for the state backend on bumba
- Bitwarden cli, optionally
- [Google Cloud CLI](https://cloud.google.com/sdk/docs/install) (`gcloud`), once, to make tofu's service account, or
  every time, to sign in as yourself instead

## Once

### Google Cloud

Everything Google Play is in one Google Cloud project, shared with the apps that are not in this root yet. Tofu does not
make or own that project: it adds to it, and `tofu destroy` leaves the project and the API alone.

Tofu signs in to Google as `tofu-google-play`, a service account in that project, made by hand rather than by tofu: a
root that managed its own credential could delete it halfway through an apply. It may manage service accounts, their
keys and the project's APIs, and read the project, in that project only:

```bash
p=pc-api-4874872537288450742-653    # google_project in providers.tf
sa=tofu-google-play@$p.iam.gserviceaccount.com

# The APIs the service account's own calls go through, which count against
# this project. Tofu cannot turn on the one it would turn them on with.
gcloud services enable serviceusage.googleapis.com iam.googleapis.com cloudresourcemanager.googleapis.com --project="$p"

gcloud iam service-accounts create tofu-google-play --project="$p" \
  --display-name="Tofu: home's github root" \
  --description="Applies tofu/environments/github in github.com/wim07101993/home."
# browser: reading the project itself, which the provider does for every API
# it has turned on.
for role in iam.serviceAccountAdmin iam.serviceAccountKeyAdmin serviceusage.serviceUsageAdmin browser; do
  gcloud projects add-iam-policy-binding "$p" --member="serviceAccount:$sa" --role="roles/$role" --condition=None
done
```

Its key goes straight into the vault, through `../production/bw-seed.sh`, which reads it from the environment as
`GOOGLE_CREDENTIALS` (see Bitwarden, below):

```bash
d="$(mktemp -d)"
gcloud iam service-accounts keys create "$d/key.json" --iam-account="$sa"
GOOGLE_CREDENTIALS="$(jq -c . "$d/key.json")" bash ../production/bw-seed.sh
rm -r "$d"
```

That key may mint keys for every service account in the project, the publishers of apps outside this root included:
it is worth the vault, and nothing less.

Without it, tofu signs in as you, through gcloud's application default credentials:
`gcloud auth application-default login`. The provider counts its calls against the project itself (`billing_project`),
so those need no quota project of their own.

If your Google account is part of a Google Cloud organization, its policy may forbid service account keys
(`iam.disableServiceAccountKeyCreation`); making either key then fails. A personal account has no organization, and no
such policy.

### GitHub

A token that may write the Actions secrets and variables of the repositories above: a
[fine-grained token](https://github.com/settings/personal-access-tokens/new) with access to only those repositories and
the permissions "Secrets" and "Variables", read and write. `export GITHUB_TOKEN="$(gh auth token)"` works as well, with
the broader scope `gh` was given.

### Bitwarden

`env.sh` looks up `GOOGLE_CREDENTIALS` and `GITHUB_TOKEN` in production's `tofu` folder, through each item's `env`
field, as it does the state passphrase and the backend's password. `../production/bw-seed.sh` writes them, as "google
play tofu key" and "github actions token", from the environment or a prompt, like every other input.

The Android upload keys are items of their own in the same folder, one per app, made by hand: a keystore is too long
for the password field `bw-seed.sh` writes, and is not a value to type at a prompt. `bw-seed.sh` lists them as "not
written by this script"; leave them. Each holds:

| Where              | What                                                                                   |
|--------------------|----------------------------------------------------------------------------------------|
| notes              | the keystore, base64: `base64 -w0 upload-keystore.jks`                                 |
| field `env`        | `TF_VAR_score_upload_key` or `TF_VAR_qr_code_generator_upload_key`                     |
| field `store password` | the keystore's password                                                            |
| field `key alias`  | the key's alias in it                                                                  |
| field `key password` | the key's password                                                                   |

The key is the one the Play Console knows as the app's upload key: a different one signs builds that Google Play
refuses. Before the first apply that writes it, check its fingerprint against the Play Console's, under Test and release
→ App integrity → Play app signing, "Upload key certificate":

```bash
. ./env.sh
d="$(mktemp -d)"
jq -r .keystore <<<"$TF_VAR_score_upload_key" | base64 -d > "$d/keystore"
STOREPASS="$(jq -r .store_password <<<"$TF_VAR_score_upload_key")" \
  keytool -list -v -keystore "$d/keystore" -storepass:env STOREPASS | grep SHA256
rm -r "$d"
```

## Apply

```bash
cd tofu/environments/github
. ./env.sh
tofu init
tofu apply
```

Then, in the [Play Console](https://play.google.com/console), under Users and permissions, invite the address from
`tofu output -raw score_service_account`. Give it access to the app only, with permission to release to testing tracks
and to edit the store listing; to production as well, if the app's releases go there. That grant is the one part no
provider can make. The invite can only name an app that exists in the Play Console.

## Rotating a key

```bash
tofu apply -replace=google_service_account_key.score
```

The secret in the repository follows in the same apply; the old key is deleted.

Tofu's own key is rotated by hand: a new one into the vault as in "Once", then the old one deleted, which
`gcloud iam service-accounts keys list --iam-account="$sa"` names.

## Another app

A file like `score.tf`, with what that app's workflows need. For Google Play: its own service account, key and secret,
and its own invite in the Play Console. One account per app keeps each repository's key to its own app.

A secret or variable the repository already has, set by hand, is taken over without an `import` for a secret (GitHub
overwrites one), and with one for a variable (GitHub refuses to make one that is there), as `FRONTEND_PROD_CONFIG` in
`score.tf`.

An app that already has an account, made by hand, keeps it: an `import` block adopts it, as in `qr_code_generator.tf`,
and its invite in the Play Console stays as it is. Its old key cannot be adopted (Google hands out a key's private half
only once), so tofu makes a new one and overwrites the repository's secret with it. The old key stays valid until it is
deleted, by hand, once a release has gone through with the new one:

```bash
gcloud iam service-accounts keys list --managed-by=user --iam-account=<email>
gcloud iam service-accounts keys delete <the old key id> --iam-account=<email>
```

## QR code generator

Its account, `fastlane`, was made in 2023 with the role "Service Account User" on the whole project, which publishing
does not need and tofu does not manage. Taken away by hand:

```bash
gcloud projects remove-iam-policy-binding pc-api-4874872537288450742-653 \
  --member=serviceAccount:fastlane@pc-api-4874872537288450742-653.iam.gserviceaccount.com \
  --role=roles/iam.serviceAccountUser --condition=None
```

## Taking it down

```bash
tofu destroy
```

Deletes the service accounts, their keys and the secrets and variables in the repositories, adopted accounts included,
and with them their invites in the Play Console. The shared project, the Android Publisher API in it, and the accounts of apps outside
this root stay.
