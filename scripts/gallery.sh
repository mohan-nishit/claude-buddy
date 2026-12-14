#!/usr/bin/env bash
# Builds the app and renders the README's gallery: every buddy in every state on one sheet.
#
#   scripts/gallery.sh              write docs/gallery.png
#   scripts/gallery.sh <file.png>   write somewhere else
#
# Installed buddy packs are drawn too, so render docs/gallery.png from a checkout without any.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/docs/gallery.png}"

packs=$(find "$ROOT/Sources/ClaudeBuddy/Packs" -mindepth 1 -maxdepth 1 ! -name README.md ! -name '.*' | wc -l | tr -d ' ')
if [[ $packs -gt 0 && -z ${1:-} ]]; then
  echo "Note: $packs buddy pack(s) installed; their buddies will be in the gallery too." >&2
fi

"$ROOT/scripts/build.sh"
mkdir -p "$(dirname "$OUT")"
"$ROOT/build/ClaudeBuddy.app/Contents/MacOS/ClaudeBuddy" --gallery "$OUT"
echo "$(du -k "$OUT" | cut -f1) KB"
