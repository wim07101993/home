#!/usr/bin/env bash
#
# Writes every credential of the test environment into Bitwarden: one item per
# secret, all in this environment's folder, "tofu test-cardabase" (override with
# TOFU_TEST_CARDABASE_BW_FOLDER). Nothing of it goes into production's folder.
#
#   . ./env.sh                 # or, the first time, . ../production/env.sh
#   export BW_SESSION="$(bw unlock --raw)"
#   bash bw-seed.sh
#
# Run it, not source it. Sourcing an env.sh first lets it read tofu state, this
# root's and production's: both share the backend and the passphrase.
#
# Two kinds of item, as in ../production/bw-seed.sh:
#
#   INPUT      a value tofu reads; env.sh exports it, and finds the item through
#              its custom field "env", which holds the variable's exact name.
#              Every input is production's: the state backend and passphrase
#              are copied from the items production's env.sh reads, the rest
#              from production's outputs, so there is nothing to type.
#   GENERATED  a value tofu made into its state. State is authoritative; the
#              vault copy is for signing in by hand.
#
# An input is resolved from production's output, the environment, the item
# itself, production's item, and only then a prompt; a generated value only from
# state. Production's output comes first: when production replaces the org's
# key, the copy here follows it. An empty answer skips the item rather than
# storing "".
#
# Re-running is safe: items are matched on their exact name and updated, never
# duplicated. Items in the folder that this script does not write are listed at
# the end, to delete by hand.
set -uo pipefail

FOLDER_NAME="${TOFU_TEST_CARDABASE_BW_FOLDER:-tofu test-cardabase}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# name | username | uri | env variable | state address | production output | description
#
# Names start with "test-cardabase", so none is also the name of a production
# item: the bw-seed scripts match items by exact name across the whole vault.
# state address      <module>:<random_password name>, an empty module for the
#                    root.
# production output  an output of ../production the input is copied from.
ITEMS=(
  # --- inputs ---------------------------------------------------------------
  "test-cardabase tofu state passphrase|||TF_VAR_state_passphrase|||encrypts tofu's state and plans; production's passphrase"
  "test-cardabase tofu state db|tofu_state||TOFU_STATE_DB_PASSWORD|||the state BACKEND's role, on bumba's postgres; production's"
  "test-cardabase plop postgres superuser|postgres||TF_VAR_plop_pg_superuser_password||plop_pg_superuser_password|production's cluster on plop, which holds this environment's database"
  "test-cardabase zitadel org|||TF_VAR_zitadel_org_id||test_cardabase_zitadel_org_id|this environment's org in production's Zitadel"
  "test-cardabase zitadel key|||TF_VAR_zitadel_key||test_cardabase_zitadel_key|the JSON key of that org's owner; manages that org and nothing else"

  # --- generated --------------------------------------------------------------
  "test-cardabase test user|test@cardabase.test.wvl.app|https://auth.wvl.app||:test_user||signs in to the app against this environment's server"
)

# Bitwarden's URI match type 1, "host": hostname and port must both match. The
# test user signs in at production's Zitadel, so it is offered there.
URI_MATCH=1

# from_state <module> <random_password name>: its value in tofu state.
from_state() {
  [ -n "$_state_json" ] || return 1
  jq -r --arg m "$1" --arg n "$2" \
    '.resources[]? | select((.module // "")==$m and .type=="random_password" and .name==$n)
     | .instances[0].attributes.result // empty' <<<"$_state_json" 2>/dev/null | grep . || return 1
}

# from_production <output>: production's output, raw.
from_production() {
  tofu -chdir="$SCRIPT_DIR/../production" output -raw "$1" 2>/dev/null | grep . || return 1
}

# item_named NAME -> the item named exactly NAME, as JSON; nothing if none.
# From the listing taken at the start, not `bw get item`, which matches
# substrings. When several items carry the name, the one in the folder wins
# and the others are listed, to delete by hand.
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

bw sync >/dev/null || { echo "bw sync failed" >&2; exit 1; }

folder_id="$(bw list folders --search "$FOLDER_NAME" \
  | jq -r --arg n "$FOLDER_NAME" '[.[] | select(.name==$n)][0].id // empty')"
if [ -z "$folder_id" ]; then
  folder_id="$(jq -nc --arg n "$FOLDER_NAME" '{name: $n}' | bw encode | bw create folder | jq -r '.id')"
  [ -n "$folder_id" ] && [ "$folder_id" != null ] || { echo "bw create folder failed: $FOLDER_NAME" >&2; exit 1; }
  echo "created folder: $FOLDER_NAME"
fi

# The whole vault, ONCE. A failed listing stops the script: carrying on would
# take every item for missing and create it again.
_vault_json="$(bw list items)" || { echo "bw list items failed" >&2; exit 1; }

_state_json="$(tofu -chdir="$SCRIPT_DIR" state pull 2>/dev/null)" || _state_json=""
[ -n "$_state_json" ] || echo "could not read tofu state (source env.sh first?) -- generated values are left as the vault has them" >&2

managed='[]'
for spec in "${ITEMS[@]}"; do
  IFS='|' read -r name user uri env state output desc <<<"$spec"
  managed="$(jq -c --arg n "$name" '. + [$n]' <<<"$managed")"
  existing="$(item_named "$name")"
  val="" src=""

  if [ -n "$state" ]; then
    val="$(from_state "${state%%:*}" "${state#*:}" || true)"
    [ -n "$val" ] && src="tofu state"
    if [ -z "$val" ]; then
      printf '  %-40s [left as it is -- not in state]\n' "$name"
      continue
    fi
  else
    if [ -n "$output" ]; then
      val="$(from_production "$output" || true)"
      [ -n "$val" ] && src="production's output"
    fi
    # The environment, so sourcing env.sh first avoids retyping.
    if [ -z "$val" ] && [ -n "${!env:-}" ]; then
      val="${!env}" src="env"
    fi
    if [ -z "$val" ] && [ -n "$existing" ]; then
      val="$(jq -r '.login.password // empty' <<<"$existing")"
      [ -n "$val" ] && src="vault"
    fi
    # Production's item for the same variable: any item outside this folder
    # whose "env" field names it.
    if [ -z "$val" ]; then
      val="$(jq -r --arg n "$env" --arg f "$folder_id" \
        '[.[] | select(.folderId != $f and any(.fields[]?; .name=="env" and .value==$n))][0].login.password // empty' \
        <<<"$_vault_json")"
      [ -n "$val" ] && src="production's item"
    fi
    if [ -z "$val" ]; then
      printf '  %s\n    %s\n    value (empty to skip): ' "$name" "$desc"
      IFS= read -rs val < /dev/tty; printf '\n'
      [ -n "$val" ] || { printf '    skipped\n'; continue; }
      src="typed"
    fi
  fi

  addr="${state%%:*}"; addr="${addr:+$addr.}random_password.${state#*:}"
  if [ -n "$env" ]; then
    notes="$desc

Read by tofu/environments/test-cardabase/env.sh as $env, which it finds through
this item's \"env\" field, not its name."
    fields="$(jq -nc --arg v "$env" '[{name: "env", value: $v, type: 0}]')"
  else
    notes="$desc

Generated by tofu ($addr in tofu/environments/test-cardabase); state is
authoritative. Re-run that directory's bw-seed.sh after a rotation -- editing
this by hand is overwritten, and does not change what the server accepts."
    fields='[]'
  fi
  uris="$(jq -nc --arg u "$uri" --argjson m "$URI_MATCH" \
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
    printf '  %-40s [updated, %s]\n' "$name" "$src"
  else
    jq -nc --arg folder "$folder_id" --arg name "$name" --arg n "$notes" --argjson f "$fields" \
           --arg u "$user" --arg p "$val" --argjson uris "$uris" '{
      organizationId: null, collectionIds: null, folderId: $folder,
      type: 1, name: $name, notes: $n, favorite: false,
      fields: $f,
      login: { username: (if $u == "" then null else $u end), password: $p, totp: null, uris: $uris },
      reprompt: 0
    }' | bw encode | bw create item >/dev/null || { echo "bw create failed: $name" >&2; exit 1; }
    printf '  %-40s [created, %s]\n' "$name" "$src"
  fi
done

others="$(bw list items --folderid "$folder_id" \
  | jq -r --argjson m "$managed" '.[] | select(.name as $n | $m | any(. == $n) | not) | "  \(.name)\t\(.id)"')"
if [ -n "$others" ]; then
  echo
  echo "Also in the $FOLDER_NAME folder, not written by this script:"
  printf '%s\n' "$others"
fi
