#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_DIR="$ROOT/cipher-1958-demo"
. "$ROOT/tools/godot-bin.sh"
GODOT_BIN="$(godot_find_bin "$ROOT")" || { godot_usage_error; exit 1; }

node "$ROOT/tools/mission-catalog-check.js"
mkdir -p "$ROOT/build"
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --import --quiet

case "${1:-}" in
    --pack)
        "$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-pack "Windows Desktop" "$ROOT/build/Cipher1958.pck"
        ;;
    --windows)
        "$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-release "Windows Desktop" "$ROOT/build/Cipher1958.exe"
        ;;
    *)
        echo '用法：npm run godot:pack 或 npm run godot:export:windows' >&2
        exit 1
        ;;
esac
