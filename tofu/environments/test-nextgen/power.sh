#!/usr/bin/env bash
#
# Turns this environment on or off, without touching its data:
#
#   ./power.sh on | off | status
#
# It starts and stops the containers on plop; nothing is created or removed. Off
# survives a reboot, but `tofu apply` here starts what it finds stopped.
#
# Needs ssh to plop, not env.sh. PLOP_ADDR skips the tailscale lookup.

set -euo pipefail

case "${1:-}" in
  on | off | status) ;;
  *) echo "usage: ${0##*/} on|off|status" >&2; exit 2 ;;
esac

addr="${PLOP_ADDR:-$(tailscale ip -4 plop)}"

ssh "wim@$addr" bash -s -- "$1" <<'REMOTE'
set -euo pipefail

db=zitadel-nextgen-db
mapfile -t apps < <(docker ps -a --filter name=^zitadel-nextgen --format '{{.Names}}' | grep -vx "$db" | sort)
[ ${#apps[@]} -gt 0 ] || { echo "no zitadel-nextgen containers on $(hostname)" >&2; exit 1; }

case "$1" in
  on)
    # The others need the database when they start.
    docker start "$db" >/dev/null
    for ((waited = 0; ; waited++)); do
      [ "$(docker inspect -f '{{.State.Health.Status}}' "$db")" = healthy ] && break
      [ "$waited" -lt 60 ] || { echo "$db is not healthy after 60 seconds" >&2; exit 1; }
      sleep 1
    done
    docker start "${apps[@]}" >/dev/null
    ;;
  off)
    docker stop "${apps[@]}" >/dev/null
    docker stop "$db" >/dev/null
    ;;
esac

docker ps -a --filter name=^zitadel-nextgen --format 'table {{.Names}}\t{{.Status}}'
REMOTE
