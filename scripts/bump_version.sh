#!/usr/bin/env bash
# Bump atau set versi aplikasi di pubspec.yaml.
#
# Penggunaan:
#   ./scripts/bump_version.sh            # naikkan patch (x.y.z -> x.y.(z+1))
#   ./scripts/bump_version.sh 2.1.0      # set versi manual (format x.y.z)
#
# Versi yang dihasilkan otomatis ditambahkan build number +1.
# UI membaca versi via package_info_plus, jadi tidak perlu edit manual.
set -euo pipefail

FILE="pubspec.yaml"

if [[ $# -gt 0 ]]; then
  new_version="$1"
  if ! [[ "$new_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Format versi tidak valid: $new_version (harus x.y.z)" >&2
    exit 1
  fi
else
  current=$(grep -E '^version:' "$FILE" | sed -E 's/^version:[[:space:]]*//; s/\+.*//')
  IFS='.' read -r major minor patch <<< "$current"
  new_patch=$((patch + 1))
  new_version="${major}.${minor}.${new_patch}"
fi

sed -i.bak -E "s/^version:.*/version: ${new_version}+1/" "$FILE"
rm -f "${FILE}.bak"
echo "Version set to ${new_version}+1"
