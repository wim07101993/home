#!/usr/bin/env bash
#
# Writes every secret this repo needs into Bitwarden: one item per secret, all
# in one folder (default "tofu", override with TOFU_BW_FOLDER).
#
#   bash bw-seed.sh
#
# Run it, not source it. Requires an unlocked vault:
#
#   export BW_SESSION="$(bw unlock --raw)"
#
# Names start with the host a secret belongs to -- "mindy backrest wim",
# "bumba postgres superuser" -- or, for one that belongs to no host, with what
# it is for: "hetzner", "tofu", "mailgun", "backrest".
#
# TWO KINDS of item, and the ITEMS table below says which:
#
#   INPUT      a value tofu READS; env.sh exports it. The item carries a custom
#              field "env" holding the variable's exact name, and that field is
#              what env.sh finds it by -- never the item's name, so renaming an
#              item here cannot break env.sh. The vault is the source of truth.
#   GENERATED  a value tofu made, or adopted, into its state. State is
#              authoritative; the vault copy is the one you need to log in by
#              hand, or to rebuild state from nothing.
#
# Each value is resolved in order: tofu state, the environment, a tfvars file,
# the item itself, the old single "tofu home" item, and only then a prompt --
# never for a GENERATED value, where a typed one would look right and not work.
# An empty answer SKIPS the item rather than storing "": an empty secret that
# looks present is worse than an absent one, which is the failure that put an
# empty password into tofu state on 2026-09-19.
#
# Re-running is safe: items are matched on their exact name and updated, never
# duplicated. Items in the folder that this script does not write are listed at
# the end, to delete by hand.
set -uo pipefail

FOLDER_NAME="${TOFU_BW_FOLDER:-tofu}"

# Before one item per secret, this script wrote every secret as a custom field
# on this one item, named after the variable. Still read, for values that only
# it holds; delete it once its fields are all in the folder.
LEGACY_ITEM="tofu home"

# Where this script lives, so the tfvars lookup below does not depend on the
# caller's working directory -- same reasoning as _tofu_dir in env.sh.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# name | username | uri | env variable | state address | description
#
# uri            where Bitwarden offers the login; several are separated by
#                spaces. See URI_MATCH for how they are matched.
# env variable   set for an INPUT: the exact name env.sh exports. TF_VAR_* must
#                match a `variable` block in the root -- rename one without the
#                other and tofu silently falls back to prompting. Also set for a
#                GENERATED value another root takes as an input: that root's
#                env.sh finds it the same way.
# state address  set for a GENERATED value: <module>:<random_password name>, or
#                <module>:<type>.<name>.<attribute> for any other resource, with
#                an empty module for a root-module resource.
#
# Order is the order of the prompts.
ITEMS=(
  # --- inputs ---------------------------------------------------------------
  "hetzner cloud token|||HCLOUD_TOKEN||Hetzner Cloud API token, read and write"
  "tofu state db|tofu_state||TOFU_STATE_DB_PASSWORD||the state BACKEND's role, on bumba's postgres"
  "tofu state passphrase|||TF_VAR_state_passphrase||encrypts tofu's state and plans, 16+ chars"
  "bumba postgres superuser|postgres||TF_VAR_bumba_pg_superuser_password||bumba's cluster; also /docker-volumes/db/db_password.txt there"
  "mailgun api key|||TF_VAR_mailgun_api_key||mints every SMTP credential"
  "plop banki kitchenowl token|||TF_VAR_banki_kitchenowl_token||KitchenOwl long-lived token banki imports with"
  "google play tofu key|||GOOGLE_CREDENTIALS||JSON key of tofu-google-play, which ../github signs in to Google as; one line (jq -c)"
  "github actions token|||GITHUB_TOKEN||may write the Actions secrets and variables of the repositories ../github writes to"

  # --- generated --------------------------------------------------------------
  "mindy postgres superuser|postgres|||:mindy_pg_superuser|mindy's cluster; its container re-applies it on every start"
  "plop postgres superuser|postgres||TF_VAR_plop_pg_superuser_password|:plop_pg_superuser|banki's cluster; its container re-applies it on every start. test-cardabase creates its database in it"
  "mindy immich postgres superuser|postgres|||:immich_pg_superuser|immich's own cluster, mindy:5434; its container re-applies it on every start"
  "mindy immich db|immich|||module.immich:db|immich's own role in its cluster"
  "bumba zitadel masterkey||||module.zitadel_server:masterkey|encrypts zitadel's data -- IRREPLACEABLE"
  "bumba zitadel test-cardabase org|||TF_VAR_zitadel_org_id|:zitadel_org.test_cardabase.id|the org ../test-cardabase manages"
  "bumba zitadel test-cardabase key|||TF_VAR_zitadel_key|:zitadel_machine_key.test_cardabase_tofu.key_details|JSON key of that org's owner; ../test-cardabase manages the org with it, and nothing else"
  "backrest repository||||:backrest_repository|encrypts the restic repositories -- lost = unreadable"
  "hetzner storage box||||module.hetzner:storage_box|Storage Box snow-white, main account"

  # --- generated, with a login page -------------------------------------------
  "mindy filebrowser admin|admin|https://drive.wvl.app||module.file_browser:admin|local admin, the fallback when OIDC is down"
  "mindy backrest wim|wim|http://${MINDY_ADDR:-100.127.106.121}:9898||module.backrest_mindy:ui|backrest web UI"
  "mindy traefik admin|admin|https://traefik.wvl.app/dashboard/||module.mindy_traefik:dashboard|traefik dashboard"
  "bumba traefik admin|admin|https://wvl.app/dashboard/||module.reverse_proxy_bumba:dashboard|traefik dashboard"
  "bumba ntfy wim|wim|https://ntfy.wvl.app||module.ntfy:wim|ntfy"
  "plop adguard wim|wim|http://plop.home:3000||module.adguard_home:admin|AdGuard Home"
  "plop backrest wim|wim|http://${PLOP_ADDR:-100.117.36.52}:9898||module.backrest_plop:ui|backrest web UI"
  "plop forgejo wim|wim|http://${PLOP_ADDR:-100.117.36.52}:3001||module.forgejo:admin|forgejo"
  "samson adguard wim|wim|http://samson.home:3000||module.adguard_home_samson:admin|AdGuard Home"
  "samson backrest wim|wim|http://${SAMSON_ADDR:-100.71.248.106}:9898||module.backrest_samson:ui|backrest web UI"
  "samson ftp wim|wim|ftp://${SAMSON_ADDR:-100.71.248.106}||module.ftp:this|ftp"
  "samson navidrome admin|admin|https://music.wvl.app/app/ http://${SAMSON_ADDR:-100.71.248.106}:4533/app/||module.navidrome:admin|navidrome; the password is changed in its UI, not by tofu"
)

# Its password is changed in navidrome's UI after the first start, so the vault
# keeps it instead of taking it from state; only the rest of the item is
# updated.
PASSWORD_KEPT_FROM_VAULT="samson navidrome admin"

# Bitwarden's URI match type 1, "host": hostname and port must both match.
# Not the default "base domain", under which every *.wvl.app login is offered
# on every wvl.app site.
URI_MATCH=1

# Except where the host is shared, matched on how the address STARTS instead
# (Bitwarden's type 2). music.wvl.app is feishin, whose login also takes
# navidrome users; navidrome's own UI is only /app/ there. On host matching the
# admin was offered on feishin's login as well.
declare -A URI_MATCH_FOR=(
  ["samson navidrome admin"]=2
)

# from_state <module> <resource>: its value in tofu state. <resource> is a
# random_password's name, for its result, or <type>.<name>.<attribute>.
from_state() {
  local type=random_password name="$2" attr=result
  [[ "$2" == *.*.* ]] && IFS=. read -r type name attr <<<"$2"
  [ -n "$_state_json" ] || return 1
  jq -r --arg m "$1" --arg t "$type" --arg n "$name" --arg a "$attr" \
    '.resources[]? | select((.module // "")==$m and .type==$t and .name==$n)
     | .instances[0].attributes[$a] // empty' <<<"$_state_json" 2>/dev/null | grep . || return 1
}

# VARNAME -> the value a tfvars file already defines, if any.
#
# env.sh deliberately does NOT export these: a *.auto.tfvars entry beats a
# TF_VAR_ environment variable at apply time, so exporting one would be a
# value that looks authoritative and is not. That leaves them invisible to the
# environment, and a secret that lives only in a gitignored file on one laptop
# is the one most worth having a vault copy of.
#
# Same matcher as _tofu_has_tfvar in env.sh, and the same reason for demanding
# a non-empty value: a secrets.auto.tfvars copied from the .example and not yet
# filled in would otherwise seed the vault with "".
from_tfvars() {   # from_tfvars VARNAME
  local n="${1#TF_VAR_}"
  [ "$n" = "$1" ] && return 1
  sed -nE "s/^[[:space:]]*${n}[[:space:]]*=[[:space:]]*\"([^\"]+)\".*/\\1/p" \
    "$SCRIPT_DIR"/*.auto.tfvars "$SCRIPT_DIR"/terraform.tfvars 2>/dev/null \
    | head -1 | grep . || return 1
}

# item_named NAME -> the item named exactly NAME, as JSON; nothing if none.
#
# From the listing taken at the start, not `bw get item NAME`: that matches
# NAME anywhere in names, usernames and URIs, so "adguard home" also found
# "adguard home (samson)" and failed with "more than one result" -- which, read
# as "no item", created another copy on every run. When several items carry the
# name, the one in the folder wins and the others are listed, to delete by
# hand.
item_named() {
  local matches count
  matches="$(jq -c --arg n "$1" --arg f "$folder_id" \
    '[.[] | select(.name==$n)] | sort_by(.folderId != $f)' <<<"$_vault_json")"
  count="$(jq 'length' <<<"$matches")"
  if [ "$count" -gt 1 ]; then
    printf '  %s: %s items with this name, keeping %s. Delete the others with:\n' \
      "$1" "$count" "$(jq -r '.[0].id' <<<"$matches")" >&2
    jq -r '.[1:][] | "      bw delete item \(.id)"' <<<"$matches" >&2
  fi
  jq -c '.[0] // empty' <<<"$matches"
}

command -v bw >/dev/null 2>&1 || { echo "bw not installed" >&2; exit 1; }
command -v jq >/dev/null 2>&1 || { echo "jq not installed" >&2; exit 1; }
case "$(bw status 2>/dev/null)" in
  *'"status":"unlocked"'*) ;;
  *) echo 'vault is locked. export BW_SESSION="$(bw unlock --raw)"' >&2; exit 1 ;;
esac

# Synced first, so a folder or item made on another device is found rather
# than made twice.
bw sync >/dev/null || { echo "bw sync failed" >&2; exit 1; }

# `--search` matches substrings, so the exact name is picked out with jq.
folder_id="$(bw list folders --search "$FOLDER_NAME" \
  | jq -r --arg n "$FOLDER_NAME" '[.[] | select(.name==$n)][0].id // empty')"
if [ -z "$folder_id" ]; then
  folder_id="$(jq -nc --arg n "$FOLDER_NAME" '{name: $n}' | bw encode | bw create folder | jq -r '.id')"
  [ -n "$folder_id" ] && [ "$folder_id" != null ] || { echo "bw create folder failed: $FOLDER_NAME" >&2; exit 1; }
  echo "created folder: $FOLDER_NAME"
fi

# The whole vault, ONCE: every lookup below is a jq over this. A failed listing
# stops the script -- carrying on would take every item for missing and create
# it again.
_vault_json="$(bw list items)" || { echo "bw list items failed" >&2; exit 1; }

# State is pulled once too. -chdir makes it work from any directory.
_state_json="$(tofu -chdir="$SCRIPT_DIR" state pull 2>/dev/null)" || _state_json=""
[ -n "$_state_json" ] || echo "could not read tofu state (source env.sh first?) -- generated values are left as the vault has them" >&2

legacy="$(item_named "$LEGACY_ITEM")"

managed='[]'
for spec in "${ITEMS[@]}"; do
  IFS='|' read -r name user uri env state desc <<<"$spec"
  managed="$(jq -c --arg n "$name" '. + [$n]' <<<"$managed")"
  existing="$(item_named "$name")"
  val="" src=""

  # 1. tofu state, for the values tofu owns. AUTHORITATIVE -- checked before
  #    the vault, so a rotation propagates instead of a stale copy winning.
  #    Except the one whose password the vault keeps, once it has an item.
  if [ -n "$state" ] && { [ "$name" != "$PASSWORD_KEPT_FROM_VAULT" ] || [ -z "$existing" ]; }; then
    val="$(from_state "${state%%:*}" "${state#*:}" || true)"
    [ -n "$val" ] && src="tofu state"
  fi

  # 2. the environment, so sourcing env.sh first avoids retyping.
  if [ -z "$val" ] && [ -n "$env" ] && [ -n "${!env:-}" ]; then
    val="${!env}" src="env"
  fi

  # 3. a tfvars file, which env.sh leaves out of the environment on purpose.
  #    Ahead of the vault because it is what tofu actually reads.
  if [ -z "$val" ] && [ -n "$env" ]; then
    val="$(from_tfvars "$env" || true)"
    [ -n "$val" ] && src="tfvars"
  fi

  # 4. what the item already holds, so a skipped prompt keeps its value.
  if [ -z "$val" ] && [ -n "$existing" ]; then
    val="$(jq -r '.login.password // empty' <<<"$existing")"
    [ -n "$val" ] && src="vault"
  fi

  # 5. the old single item, by the variable's name.
  if [ -z "$val" ] && [ -n "$env" ] && [ -n "$legacy" ]; then
    val="$(jq -r --arg n "$env" '.fields[]? | select(.name==$n) | .value // empty' <<<"$legacy")"
    [ -n "$val" ] && src="$LEGACY_ITEM"
  fi

  # 6. a prompt -- only for inputs. A generated value that is in neither state
  #    nor the vault is not in state yet; it is written after the apply that
  #    makes it.
  if [ -z "$val" ]; then
    if [ -n "$state" ]; then
      printf '  %-36s [skipped -- not in state yet]\n' "$name"
      continue
    fi
    printf '  %s\n    %s\n    value (empty to skip): ' "$name" "$desc"
    IFS= read -rs val < /dev/tty; printf '\n'
    [ -n "$val" ] || { printf '    skipped\n'; continue; }
    src="typed"
  fi

  # Its address in state, e.g. module.forgejo.random_password.admin.
  addr="${state#*:}"
  [[ "$addr" == *.*.* ]] && addr="${addr%.*}" || addr="random_password.$addr"
  module="${state%%:*}"; addr="${module:+$module.}$addr"

  if [ -n "$env" ] && [ -n "$state" ]; then
    notes="$desc

Generated by tofu ($addr); state is
authoritative. Re-run tofu/environments/production/bw-seed.sh after a rotation -- editing this by hand
is overwritten. Another root's env.sh reads it as $env, which it finds through
this item's \"env\" field, not its name."
    fields="$(jq -nc --arg v "$env" '[{name: "env", value: $v, type: 0}]')"
  elif [ -n "$env" ]; then
    notes="$desc

Read by tofu/environments/*/env.sh as $env, which it finds through this item's \"env\"
field, not its name. The vault is the source of truth: change it here, then
source env.sh again."
    fields="$(jq -nc --arg v "$env" '[{name: "env", value: $v, type: 0}]')"
  else
    notes="$desc

Generated by tofu ($addr); state is
authoritative. Re-run tofu/environments/production/bw-seed.sh after a rotation -- editing this by hand
is overwritten, and the value here does not change what the server accepts."
    fields='[]'
  fi
  if [ "$name" = "$PASSWORD_KEPT_FROM_VAULT" ]; then
    notes="$desc

Its first password was generated by tofu ($addr);
after that it is changed in the UI, so this item, not state, holds it."
  fi
  uris="$(jq -nc --arg u "$uri" --argjson m "${URI_MATCH_FOR[$name]:-$URI_MATCH}" \
    '$u | split(" ") | map(select(. != "") | {match: $m, uri: .})')"

  if [ -n "$existing" ]; then
    jq -c --arg folder "$folder_id" --arg n "$notes" --argjson f "$fields" \
          --arg u "$user" --arg p "$val" --argjson uris "$uris" \
       '.type = 1
        | .folderId = $folder
        | .notes = $n
        | .fields = ([(.fields // [])[] | select(.name != "env")] + $f)
        | .login = ((.login // {}) + {
            username: (if $u == "" then null else $u end),
            password: $p,
            uris: $uris
          })' <<<"$existing" \
      | bw encode | bw edit item "$(jq -r '.id' <<<"$existing")" >/dev/null \
      || { echo "bw edit failed: $name" >&2; exit 1; }
    printf '  %-36s [updated, %s]\n' "$name" "$src"
  else
    jq -nc --arg folder "$folder_id" --arg name "$name" --arg n "$notes" --argjson f "$fields" \
           --arg u "$user" --arg p "$val" --argjson uris "$uris" '{
      organizationId: null, collectionIds: null, folderId: $folder,
      type: 1, name: $name, notes: $n, favorite: false,
      fields: $f,
      login: { username: (if $u == "" then null else $u end), password: $p, totp: null, uris: $uris },
      reprompt: 0
    }' | bw encode | bw create item >/dev/null || { echo "bw create failed: $name" >&2; exit 1; }
    printf '  %-36s [created, %s]\n' "$name" "$src"
  fi
done

# What else is in the folder: items from before this layout, renamed ones, or
# your own. Listed, never deleted.
others="$(bw list items --folderid "$folder_id" \
  | jq -r --argjson m "$managed" '.[] | select(.name as $n | $m | any(. == $n) | not) | "  \(.name)\t\(.id)"')"
if [ -n "$others" ]; then
  echo
  echo "Also in the $FOLDER_NAME folder, not written by this script:"
  printf '%s\n' "$others"
fi
if [ -n "$legacy" ]; then
  echo
  echo "\"$LEGACY_ITEM\" is no longer written. Once nothing above came from it, delete it:"
  echo "  bw delete item $(jq -r '.id' <<<"$legacy")"
fi
