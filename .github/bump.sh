#!/usr/bin/env bash
# Usage: .github/bump.sh <sure_version>
# Points the add-on at a Sure release and raises the add-on's patch version.
# Home Assistant does not reliably order the Sure half (2026.11.30 counts as
# older than 0.7.6-hotfix.2), so without a higher add-on half it offers no update.
# Running it again for the same Sure version changes nothing.
set -euo pipefail
v=$1
[[ "$v" =~ ^[0-9]+(\.[0-9]+)*(-hotfix\.[0-9]+)?$ ]] || { echo "Invalid version: $v" >&2; exit 1; }
grep -qxF "ARG SURE_VERSION=${v}" sure/Dockerfile && exit 0
addon=$(grep -oP '(?<=^version: )[^-]+' sure/config.yaml)
[[ "$addon" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid add-on version: $addon" >&2; exit 1; }
addon="${addon%.*}.$((${addon##*.} + 1))"
sed -i "s/^ARG SURE_VERSION=.*/ARG SURE_VERSION=${v}/" sure/Dockerfile
sed -i "s/^version: .*/version: ${addon}-${v}/" sure/config.yaml
