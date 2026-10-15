#!/usr/bin/env bash
#
# Godot 可执行文件解析 —— 由 tools/godot-check.sh 与 tools/godot-arena.sh 共用
#
# 为什么要单独一个文件：同一份检查脚本要在 Windows 和 macOS 之间来回跑，
# 而两边的安装位置完全不同（Windows 是解压出来的单个 exe，macOS 是 .app 包），
# 把任何一边的绝对路径写死都会让另一边直接失效。
#
# 解析顺序，先命中先用：
#   1) 环境变量 GODOT_BIN
#   2) 仓库根的 .godot-bin 文件（内容是一行绝对路径；已进 .git/info/exclude，不入库）
#   3) PATH 上的 godot / godot.exe / Godot.exe
#   4) macOS 的 /Applications/Godot_mono.app
# 都没命中就报错并给出下一步，**不做全盘搜索**（扫盘既慢又可能读到工作区外的路径）。
#
# 用法：source tools/godot-bin.sh && GODOT_BIN="$(godot_find_bin "$ROOT")"

godot_find_bin() {
    local root="$1" cand pointer

    if [ -n "${GODOT_BIN:-}" ] && [ -x "$GODOT_BIN" ]; then
        printf '%s' "$GODOT_BIN"
        return 0
    fi

    pointer="$root/.godot-bin"
    if [ -f "$pointer" ]; then
        # 只取第一行，去掉行尾 \r（Windows 编辑器容易混进来）
        cand="$(head -1 "$pointer" | tr -d '\r\n')"
        if [ -n "$cand" ] && [ -x "$cand" ]; then
            printf '%s' "$cand"
            return 0
        fi
        echo "⚠ $pointer 里的路径不可执行，已忽略：$cand" >&2
    fi

    for cand in godot godot.exe Godot.exe Godot; do
        if command -v "$cand" >/dev/null 2>&1; then
            command -v "$cand"
            return 0
        fi
    done

    cand="/Applications/Godot_mono.app/Contents/MacOS/Godot"
    if [ -x "$cand" ]; then
        printf '%s' "$cand"
        return 0
    fi

    return 1
}

# 找不到时的统一提示，避免两个脚本各写一份。
godot_usage_error() {
    cat >&2 <<'MSG'
✗ 找不到可执行的 Godot 4.7.2。任选一种方式告诉脚本它在哪：
    1) 临时指定：GODOT_BIN="/d/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64.exe" tools/godot-check.sh
    2) 写进仓库根的 .godot-bin（一行绝对路径，该文件不入库）
    3) 把 Godot 加入 PATH，可执行文件名为 godot / godot.exe
MSG
}
