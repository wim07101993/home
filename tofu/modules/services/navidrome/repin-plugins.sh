#!/usr/bin/env bash
# Rewrites the sha256 of every plugin in plugins.tf to match its version.
# Renovate runs this after bumping a version (postUpgradeTasks in renovate.json).
#
# It cannot tell that an asset was renamed or now holds another build: read the
# release notes before merging.
set -euo pipefail

plugins_tf="$(dirname "$0")/plugins.tf"

# One line per plugin: repo, version, sha256, asset.
plugins="$(awk -F'"' '
  /^ *repo *=/    { repo = $2 }
  /^ *version *=/ { version = $2 }
  /^ *sha256 *=/  { sha256 = $2 }
  /^ *asset *=/   { print repo, version, sha256, $2 }
' "$plugins_tf")"

if [[ -z "$plugins" ]]; then
  echo "no plugins found in $plugins_tf" >&2
  exit 1
fi

while read -r repo version pinned asset; do
  # Of the base64, not of the file: that is what the postcondition in
  # plugins.tf can hash.
  actual="$(curl -fsSL --retry 3 "https://github.com/$repo/releases/download/$version/$asset" |
    base64 -w0 | sha256sum | cut -d' ' -f1)"
  sed -i "s/$pinned/$actual/" "$plugins_tf"
  echo "$repo $version: $actual"
done <<<"$plugins"
