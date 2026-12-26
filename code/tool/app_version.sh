#!/usr/bin/env bash
# Prints the app's version. pubspec.yaml is the only place it is written.
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(sed -nE 's/^version: *([0-9]+\.[0-9]+\.[0-9]+).*/\1/p' pubspec.yaml)
[ -n "$version" ] || { echo "No version in pubspec.yaml" >&2; exit 1; }
echo "$version"
