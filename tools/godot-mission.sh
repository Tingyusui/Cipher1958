#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_DIR="$ROOT/cipher-1958"
. "$ROOT/tools/godot-bin.sh"
GODOT_BIN="$(godot_find_bin "$ROOT")" || { godot_usage_error; exit 1; }

case "${1:-}" in
    --formal)
        "$GODOT_BIN" --headless --path "$PROJECT_DIR" --import --quiet
        exec "$GODOT_BIN" --path "$PROJECT_DIR"
        ;;
    --demo)
        DEMO_DIR="$ROOT/cipher-1958-demo"
        "$GODOT_BIN" --headless --path "$DEMO_DIR" --import --quiet
        exec "$GODOT_BIN" --path "$DEMO_DIR"
        ;;
    --verify)
        keys="$(node "$ROOT/tools/mission-catalog-check.js" --keys)"
        if [ -z "$keys" ]; then
            echo "正式任务包场景检查：当前没有任务包"
            exit 0
        fi
        logs="$(mktemp -d)"
        trap 'rm -rf "$logs"' EXIT
        "$GODOT_BIN" --headless --path "$PROJECT_DIR" --import > "$logs/import" 2>&1 || {
            cat "$logs/import"; exit 1;
        }
        while IFS= read -r key; do
            if "$GODOT_BIN" --headless --path "$PROJECT_DIR" --quit-after 180 \
                    -- "--probe-mission=$key" > "$logs/probe" 2>&1 \
                    && grep -Fxq "MISSION_OK $key" "$logs/probe" \
                    && ! grep -qE '^SCRIPT ERROR|^ERROR' "$logs/probe"; then
                echo "✓ $key · 入口场景与首帧"
            else
                cat "$logs/probe"
                exit 1
            fi
        done <<< "$keys"
        ;;
    *)
        if [[ $# -ne 1 || ( "$1" != "framework/sample" && ! "$1" =~ ^(rongjin|qp0901|flyto)/[a-z0-9]+(-[a-z0-9]+)*$ ) ]]; then
            echo '用法：npm run mission:preview -- <作者>/<任务短名>' >&2
            exit 1
        fi
        "$GODOT_BIN" --headless --path "$PROJECT_DIR" --import --quiet
        exec "$GODOT_BIN" --path "$PROJECT_DIR" -- "--mission=$1"
        ;;
esac
