#!/usr/bin/env bash
#
# Source this, do not execute it:   . ./env.sh
#
# Sets what this root needs: the state passphrase and the backend's password,
# the superuser of production's postgres on plop, the org and key it manages
# production's Zitadel with, and plop's and bumba's tailnet addresses. All of
# them have production's values, or come from production's outputs; they are
# kept apart all the same, in this environment's own Bitwarden folder.
#
# Each secret is taken, in order, from the environment, from Bitwarden, or by
# prompting. Non-interactive -- export them beforehand:
#
#   TF_VAR_state_passphrase            state encryption passphrase, production's
#   TOFU_STATE_DB_PASSWORD             the tofu_state role, for the BACKEND
#   PG_CONN_STR                        overrides TOFU_STATE_DB_PASSWORD entirely
#   TF_VAR_plop_pg_superuser_password  production's postgres on plop
#   TF_VAR_zitadel_org_id              this environment's org in production's
#                                      Zitadel
#   TF_VAR_zitadel_key                 the JSON key of that org's owner
#   PLOP_ADDR, BUMBA_ADDR              skip the `tailscale ip` lookups
#
# BITWARDEN (optional). Every credential of this environment is an item in ONE
# folder, "tofu test-cardabase" (override with TOFU_TEST_CARDABASE_BW_FOLDER),
# and an input is found through its custom field "env", which holds the
# variable's exact name -- as in ../production/env.sh. bw-seed.sh creates and
# refreshes them:
#
#   export BW_SESSION="$(bw unlock --raw)"
#   bash bw-seed.sh
#
# A missing `bw`, a locked vault or a missing item falls back to the prompt.
# TOFU_NO_BW=1 skips Bitwarden.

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
  _folder="$(bw list folders --search "${TOFU_TEST_CARDABASE_BW_FOLDER:-tofu test-cardabase}" 2>/dev/null \
    | jq -r --arg n "${TOFU_TEST_CARDABASE_BW_FOLDER:-tofu test-cardabase}" '[.[] | select(.name==$n)][0].id // empty' 2>/dev/null)"
  [ -n "$_folder" ] && _tofu_bw_json="$(bw list items --folderid "$_folder" 2>/dev/null)" || _tofu_bw_json=""
  if [ -z "$_tofu_bw_json" ] || [ "$_tofu_bw_json" = "[]" ]; then
    echo "env.sh: no bitwarden folder '${TOFU_TEST_CARDABASE_BW_FOLDER:-tofu test-cardabase}' with items in it -- prompting instead." >&2
    echo "        create it with: bash bw-seed.sh" >&2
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

# Tailnet addresses, never the public ones: the postgres connections are
# unencrypted and rely on WireGuard. Set <HOST>_ADDR to skip the lookup, or
# <HOST>_TS_HOST if the device name differs.
_tofu_addr() {   # _tofu_addr plop
  local _up _addr _ts
  _up=$(printf '%s' "$1" | tr '[:lower:]' '[:upper:]')
  _addr="${_up}_ADDR" _ts="${_up}_TS_HOST"
  if [ -z "${!_addr:-}" ]; then
    command -v tailscale >/dev/null 2>&1 || {
      echo "env.sh: no 'tailscale' command. Set $_addr." >&2
      return 1
    }
    printf -v "$_addr" '%s' "$(tailscale ip -4 "${!_ts:-$1}" 2>/dev/null)"
    [ -n "${!_addr}" ] || {
      echo "env.sh: cannot resolve '${!_ts:-$1}' on the tailnet." >&2
      echo "        Check 'tailscale status', or set $_ts / $_addr." >&2
      return 1
    }
  fi
  export "$_addr" "TF_VAR_$1_addr=${!_addr}"
}

# plop runs this environment; bumba passes *.cardabase.test.wvl.app through to
# it, and holds the state backend.
for _h in plop bumba; do
  _tofu_addr "$_h" || return 1
done
unset _h

_tofu_need TF_VAR_state_passphrase "OpenTofu state encryption passphrase (production's)" || return 1
_tofu_need TF_VAR_plop_pg_superuser_password "superuser of production's postgres on plop" || return 1
_tofu_need TF_VAR_zitadel_org_id "this environment's org id in production's Zitadel" || return 1
_tofu_need TF_VAR_zitadel_key "JSON key of that org's owner" || return 1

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

unset -f _tofu_need _tofu_bw_init _tofu_bw_get _tofu_addr
unset _tofu_bw_state _tofu_bw_hits _tofu_bw_json
echo "env.sh: environment set (plop ${PLOP_ADDR}, bumba ${BUMBA_ADDR})"
