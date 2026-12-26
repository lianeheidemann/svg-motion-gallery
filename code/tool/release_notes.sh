#!/usr/bin/env bash
# Prints the CHANGELOG.md section of the current version (or of the version
# given). Fails when there is none, so a version is never published unexplained.
set -euo pipefail
cd "$(dirname "$0")/.."
version=${1:-$(./tool/app_version.sh)}
notes=$(awk -v heading="## [$version]" '
  index($0, heading) == 1 { inside = 1; next }
  inside && /^## / { exit }
  inside { print }
' ../CHANGELOG.md | sed -e '/./,$!d')
[ -n "$notes" ] || { echo "CHANGELOG.md has no section \"## [$version]\"" >&2; exit 1; }
echo "$notes"
