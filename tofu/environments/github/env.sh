#!/usr/bin/env bash
#
# Source this, do not execute it:   . ./env.sh
#
# Sets what this root needs: production's state passphrase and backend
# password, bumba's tailnet address for that backend, a GitHub token, and the
# key of the service account tofu signs in to Google as (./readme.md, "Once").
#
# Each secret is found the way ../production/env.sh finds its own: from the
# environment, from production's Bitwarden folder, or by prompting.
# Non-interactive -- export them beforehand:
#
#   TF_VAR_state_passphrase   state encryption passphrase
#   TOFU_STATE_DB_PASSWORD    the tofu_state role, for the BACKEND
#   PG_CONN_STR               overrides TOFU_STATE_DB_PASSWORD entirely
#   GITHUB_TOKEN              may write the Actions secrets and variables of the
#                             repositories in this root: a fine-grained token
#                             with "Secrets" and "Variables: read and write" on
#                             them, or `gh auth token`
#   GOOGLE_CREDENTIALS        tofu-google-play's JSON key, read by the provider
#                             itself. Never prompted for: without it, gcloud's
#                             application default credentials are used instead
#   TF_VAR_score_upload_key, TF_VAR_qr_code_generator_upload_key
#                             the apps' Android upload keys, as JSON objects.
#                             Never prompted for either
#   BUMBA_ADDR                skips the `tailscale ip` lookup
#
# BITWARDEN (optional). Production's folder, "tofu" (override with
# TOFU_BW_FOLDER), where an item is found through its custom field "env", which
# holds the variable's exact name. A missing `bw`, a locked vault or a missing
# item falls back to the prompt. TOFU_NO_BW=1 skips Bitwarden.

# Lists the folder ONCE per sourcing: every bw call is slow.
_tofu_bw_state=""
_tofu_bw_json=""
_tofu_bw_init() {
  [ -n "$_tofu_bw_state" ] && return 0
  _tofu_bw_state=off
  [ "${TOFU_NO_BW:-}" = "1" ] && return 0
  command -v bw >/dev/null 2>&1 || return 0
  command -v jq >/dev/null 2>&1 || {
    echo "env.sh: bitwarden lookup needs jq -- prompting instead." >&2; return 0; }
  case "$(bw status 2>/dev/null)" in
    *'"status":"unlocked"'*) ;;
    *'"status":"locked"'*)
      echo "env.sh: bitwarden is locked -- prompting instead." >&2
      echo '        export BW_SESSION="$(bw unlock --raw)" to use it.' >&2
      return 0 ;;
    *'"status":"unauthenticated"'*)
      echo "env.sh: bitwarden is not logged in -- prompting instead." >&2
      return 0 ;;
    *) return 0 ;;
  esac
  # `--search` matches substrings, so the exact name is picked out with jq.
  local _folder
  _folder="$(bw list folders --search "${TOFU_BW_FOLDER:-tofu}" 2>/dev/null \
    | jq -r --arg n "${TOFU_BW_FOLDER:-tofu}" '[.[] | select(.name==$n)][0].id // empty' 2>/dev/null)"
  [ -n "$_folder" ] && _tofu_bw_json="$(bw list items --folderid "$_folder" 2>/dev/null)" || _tofu_bw_json=""
  if [ -z "$_tofu_bw_json" ] || [ "$_tofu_bw_json" = "[]" ]; then
    echo "env.sh: no bitwarden folder '${TOFU_BW_FOLDER:-tofu}' with items in it -- prompting instead." >&2
    echo "        create it with: bash ../production/bw-seed.sh" >&2
    return 0
  fi
  _tofu_bw_state=on
  return 0
}

# VARNAME -> the password of the item whose "env" field is that exact name.
_tofu_bw_get() {   # _tofu_bw_get VARNAME
  local _v
  _v="$(printf '%s' "$_tofu_bw_json" | jq -r --arg n "$1" \
    '[.[] | select(any(.fields[]?; .name=="env" and .value==$n))][0].login.password // empty' 2>/dev/null)"
  [ -n "$_v" ] || return 1
  printf '%s' "$_v"
}

_tofu_need() {   # _tofu_need VARNAME "human description"
  local _var="$1" _desc="$2" _val=""
  [ -n "${!_var:-}" ] && return 0

  _tofu_bw_init
  if [ "$_tofu_bw_state" = on ]; then
    _val="$(_tofu_bw_get "$_var" || true)"
    if [ -n "$_val" ]; then
      export "$_var=$_val"
      _tofu_bw_hits=$(( ${_tofu_bw_hits:-0} + 1 ))
      return 0
    fi
    _val=""
  fi

  # -r /dev/tty is not enough: the file can exist and still fail to open when
  # there is no controlling terminal. Try it for real.
  if ! { exec 3<>/dev/tty; } 2>/dev/null; then
    echo "env.sh: $_var is unset and there is no terminal to prompt on." >&2
    echo "        export $_var=... before sourcing this." >&2
    return 1
  fi
  printf '%s (%s): ' "$_desc" "$_var" >&3
  IFS= read -rs _val < /dev/tty
  printf '\n' >&3
  exec 3>&-
  [ -n "$_val" ] || { echo "env.sh: empty value for $_var" >&2; return 1; }
  export "$_var=$_val"
}

# Google: tofu-google-play's key, from the environment or the vault. Not
# prompted for, as the other secrets are: a JSON key does not survive being
# typed. Without one, gcloud's application default credentials (or a file named
# by GOOGLE_APPLICATION_CREDENTIALS) sign tofu in as you; those are only checked
# for, so a missing login fails here rather than halfway into a plan.
if [ -z "${GOOGLE_CREDENTIALS:-}" ]; then
  _tofu_bw_init
  if [ "$_tofu_bw_state" = on ] && _tofu_google_key="$(_tofu_bw_get GOOGLE_CREDENTIALS)"; then
    export GOOGLE_CREDENTIALS="$_tofu_google_key"
    _tofu_bw_hits=$(( ${_tofu_bw_hits:-0} + 1 ))
  elif [ -z "${GOOGLE_APPLICATION_CREDENTIALS:-}" ] \
    && [ ! -f "${CLOUDSDK_CONFIG:-$HOME/.config/gcloud}/application_default_credentials.json" ]; then
    echo "env.sh: no Google credentials: no GOOGLE_CREDENTIALS, in the environment or" >&2
    echo "        in Bitwarden, and no gcloud application default credentials." >&2
    echo "        See ./readme.md, \"Once\"." >&2
    return 1
  fi
  unset _tofu_google_key
fi

# bumba holds the state backend. Its tailnet address, never the public one: the
# postgres connection is unencrypted and relies on WireGuard. Set BUMBA_ADDR to
# skip the lookup, or BUMBA_TS_HOST if the device name differs.
if [ -z "${BUMBA_ADDR:-}" ]; then
  command -v tailscale >/dev/null 2>&1 || {
    echo "env.sh: no 'tailscale' command. Set BUMBA_ADDR." >&2
    return 1
  }
  BUMBA_ADDR="$(tailscale ip -4 "${BUMBA_TS_HOST:-bumba}" 2>/dev/null)"
  [ -n "$BUMBA_ADDR" ] || {
    echo "env.sh: cannot resolve '${BUMBA_TS_HOST:-bumba}' on the tailnet." >&2
    echo "        Check 'tailscale status', or set BUMBA_TS_HOST / BUMBA_ADDR." >&2
    return 1
  }
fi
export BUMBA_ADDR

# The Android upload keys, each from the item whose "env" field is the
# variable's name: the keystore, base64, in its notes, and what opens it in the
# fields "store password", "key alias" and "key password" (./readme.md,
# "Bitwarden"). Not prompted for, for the same reason as the Google key.
for _tofu_var in TF_VAR_score_upload_key TF_VAR_qr_code_generator_upload_key; do
  [ -n "${!_tofu_var:-}" ] && continue
  _tofu_bw_init
  _tofu_val=""
  [ "$_tofu_bw_state" = on ] && _tofu_val="$(printf '%s' "$_tofu_bw_json" | jq -c --arg n "$_tofu_var" '
    [.[] | select(any(.fields[]?; .name=="env" and .value==$n))][0] // empty
    | (.fields // []) as $f
    | def field($k): [$f[] | select(.name==$k) | .value][0] // "";
    {keystore: ((.notes // "") | gsub("\\s"; "")),
     store_password: field("store password"),
     key_alias: field("key alias"),
     key_password: field("key password")}
    | select(all(.[]; . != ""))' 2>/dev/null)"
  if [ -z "$_tofu_val" ]; then
    echo "env.sh: no $_tofu_var: no Bitwarden item with it in its \"env\" field, or one" >&2
    echo "        missing its notes or a field. See ./readme.md, \"Bitwarden\"." >&2
    return 1
  fi
  export "$_tofu_var=$_tofu_val"
  _tofu_bw_hits=$(( ${_tofu_bw_hits:-0} + 1 ))
done
unset _tofu_var _tofu_val

_tofu_need TF_VAR_state_passphrase "OpenTofu state encryption passphrase (production's)" || return 1
_tofu_need GITHUB_TOKEN "GitHub token that may write the repositories' Actions secrets" || return 1

if [ -z "${PG_CONN_STR:-}" ]; then
  _tofu_need TOFU_STATE_DB_PASSWORD "postgres password for role tofu_state (backend)" || return 1

  # libpq keyword/value form, not a URI, which would need the password
  # percent-encoded. Same as ../production/env.sh.
  _pw=${TOFU_STATE_DB_PASSWORD//\\/\\\\}   # \ -> \\
  _pw=${_pw//\'/\\\'}                      # ' -> \'
  export PG_CONN_STR="host=${BUMBA_ADDR} port=5432 dbname=tofu_state user=tofu_state password='${_pw}' sslmode=disable"
  unset _pw
fi

[ "${_tofu_bw_hits:-0}" -gt 0 ] && \
  echo "env.sh: ${_tofu_bw_hits} secret(s) read from bitwarden." >&2

unset -f _tofu_need _tofu_bw_init _tofu_bw_get
unset _tofu_bw_state _tofu_bw_hits _tofu_bw_json
echo "env.sh: environment set (bumba ${BUMBA_ADDR})"
