#!/usr/bin/env bash
set -euo pipefail

DESTINATION="\${1:-build/python}"
if ! command -v uv >/dev/null 2>&1; then
  echo "uv is required. Install it from https://docs.astral.sh/uv/" >&2
  exit 1
fi

mkdir -p "$DESTINATION"
uv python install 3.11 --install-dir "$DESTINATION"
echo "CPython 3.11 installed under: $DESTINATION"
