#!/usr/bin/env bash
#
# 《密信·1958》Godot 原型 —— 无渲染自检
#
# 一条命令跑完三件事：
#   1）静态自检：字体（G-4）、五封密信的数据与旁白红线（E-7 / E-8 / E-11 / T-2）、
#      材质公式、以及每个界面场景能否实例化并跑一帧；
#   2）界面冒烟：真的点一遍道具、切一遍信封三态、翻档案、拉滑块、暂停与结算（E-18 / B-5 等）；
#   3）端到端导航：真实走 Game.goto 切场景 —— 关卡退出回书桌、书桌打开信封且界面可见；
#   4）可通关性：把 selfcheck/arena.json 里的参考路径逐关打一遍，确认都能达成任务。
#
# 注意：Godot 无渲染运行**不会快进物理** —— 一局仍按 120 Hz 的真实时间推进，
# 因此每关要等几十秒。5 关并行跑，整体约 1.5 分钟。
#
# 用法：
#   tools/godot-arena.sh                 # 静态自检 + 5 关可通关性
#   tools/godot-arena.sh --static        # 只跑静态自检 + 界面冒烟 + 端到端导航（约 30 秒）
#   tools/godot-arena.sh --level 3       # 只跑第 3 关
#   tools/godot-arena.sh --level 3 --shots "27:1.0;25:1.0" --tries 3
#
# 退出码：0 = 全部通过；1 = 有检查或关卡未通过。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_DIR="$ROOT/cipher-1958"
DEMO_DIR="$ROOT/cipher-1958-demo"
export HOME="${GODOT_CHECK_HOME:-/tmp/godot-arena-home}"
mkdir -p "$HOME" "$HOME/logs"

LEVEL_FILTER=""
SHOTS_OVERRIDE=""
TRIES=2
STATIC_ONLY=0
while [ $# -gt 0 ]; do
    case "$1" in
        --static) STATIC_ONLY=1; shift ;;
        --level) LEVEL_FILTER="${2:?--level 需要关卡号}"; shift 2 ;;
        --shots) SHOTS_OVERRIDE="${2:?--shots 需要 \"角度:力度;...\"}"; shift 2 ;;
        --tries) TRIES="${2:?--tries 需要次数}"; shift 2 ;;
        -h|--help) sed -n '2,24p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "未知参数：$1" >&2; exit 1 ;;
    esac
done

# 与 godot-check.sh 共用同一套 Godot 定位规则（Windows / macOS 安装位置不同）
. "$(dirname "${BASH_SOURCE[0]}")/godot-bin.sh"
GODOT_BIN="$(godot_find_bin "$ROOT")" || { godot_usage_error; exit 1; }

FAIL=0

check_entry() {
    local project="$1" label="$2"
    shift 2
    local log="$HOME/logs/entry-$label.log"
    if "$GODOT_BIN" --headless --path "$project" "$@" > "$log" 2>&1 \
            && ! grep -qE '^SCRIPT ERROR|^ERROR' "$log" \
            && { [ "$project" != "$PROJECT_DIR" ] || grep -q '^ENTRY_OK ' "$log"; }; then
        echo "✓ $label 默认主场景"
        return
    fi
    cat "$log"
    FAIL=1
}

check_entry "$PROJECT_DIR" "正式版" --max-fps 120 --quit-after 240 -- --probe-entry

# ---------------------------------------------------------------- 静态自检
echo "▶ 静态自检（字体 / 关卡数据 / 场景装配）"
"$GODOT_BIN" --headless --path "$PROJECT_DIR" res://scenes/debug/test_runner.tscn \
    > "$HOME/logs/selfcheck.log" 2>&1
if grep -q 'SELFCHECK_OK' "$HOME/logs/selfcheck.log"; then
    grep -E 'SELFCHECK_OK' "$HOME/logs/selfcheck.log" | sed 's/^/  /'
else
    FAIL=1
    echo "  ✗ 静态自检未通过："
    tail -30 "$HOME/logs/selfcheck.log" | sed 's/^/    /'
fi
# 静态自检期间也不该有脚本报错
if grep -qE '^SCRIPT ERROR|^ERROR' "$HOME/logs/selfcheck.log"; then
    FAIL=1
    echo "  ✗ 静态自检过程中出现引擎报错："
    grep -E '^SCRIPT ERROR|^ERROR' "$HOME/logs/selfcheck.log" | sort -u | head -5 | sed 's/^/    /'
fi

# ---------------------------------------------------------------- 界面冒烟
echo "------------------------------------------------------------"
echo "▶ 界面冒烟（主界面 / 信封三态 / 档案 / 设置 / 关卡内交互）"
"$GODOT_BIN" --headless --path "$PROJECT_DIR" res://scenes/debug/screen_smoke.tscn \
    > "$HOME/logs/smoke.log" 2>&1
if grep -q 'SMOKE_OK' "$HOME/logs/smoke.log"; then
    grep -E 'SMOKE_OK' "$HOME/logs/smoke.log" | sed 's/^/  /'
else
    FAIL=1
    echo "  ✗ 界面冒烟未通过："
    tail -20 "$HOME/logs/smoke.log" | sed 's/^/    /'
fi
if grep -qE '^SCRIPT ERROR|^ERROR' "$HOME/logs/smoke.log"; then
    FAIL=1
    echo "  ✗ 界面冒烟过程中出现引擎报错："
    grep -E '^SCRIPT ERROR|^ERROR' "$HOME/logs/smoke.log" | sort -u | head -5 | sed 's/^/    /'
fi

# ------------------------------------------------------- 端到端导航（真实切场景）
echo "------------------------------------------------------------"
echo "▶ 端到端导航（关卡 → 书桌 → 信封界面，真实走 Game.goto）"
"$GODOT_BIN" --headless --path "$PROJECT_DIR" res://scenes/debug/nav_probe.tscn \
    > "$HOME/logs/nav.log" 2>&1
if grep -q 'NAV_OK' "$HOME/logs/nav.log"; then
    grep -E 'NAV_OK' "$HOME/logs/nav.log" | sed 's/^/  /'
else
    FAIL=1
    echo "  ✗ 端到端导航未通过："
    tail -20 "$HOME/logs/nav.log" | sed 's/^/    /'
fi
if grep -qE '^SCRIPT ERROR|^ERROR' "$HOME/logs/nav.log"; then
    FAIL=1
    echo "  ✗ 端到端导航过程中出现引擎报错："
    grep -E '^SCRIPT ERROR|^ERROR' "$HOME/logs/nav.log" | sort -u | head -5 | sed 's/^/    /'
fi

if [ "$STATIC_ONLY" = "1" ]; then
    echo "------------------------------------------------------------"
    [ "$FAIL" = "0" ] && echo "✅ 静态自检 + 界面冒烟 + 端到端导航通过" || echo "❌ 静态自检 / 界面冒烟 / 端到端导航未通过"
    exit $FAIL
fi

# ---------------------------------------------------------------- 可通关性
ARENA_JSON="$DEMO_DIR/selfcheck/arena.json"
if ! "$GODOT_BIN" --headless --path "$DEMO_DIR" --import > "$HOME/logs/demo-import.log" 2>&1; then
    cat "$HOME/logs/demo-import.log"
    exit 1
fi
check_entry "$DEMO_DIR" "五关 Demo" --quit-after 12

# 从 arena.json 里取某一关的参考路径（用 Godot 读 JSON 会多起一个进程，这里直接解析）
shots_for_level() {
    local want="$1"
    python3 - "$ARENA_JSON" "$want" <<'PY'
import json, sys
data = json.load(open(sys.argv[1], encoding='utf-8'))
for row in data.get('levels', []):
    if str(row.get('id')) == sys.argv[2]:
        print(';'.join('%g:%g' % (s[0], s[1]) for s in row.get('shots', [])))
        break
PY
}

if [ -n "$LEVEL_FILTER" ]; then
    LEVELS=("$LEVEL_FILTER")
else
    # Windows Python 的 print 输出 \r\n，逐行分词后 \r 会粘在关卡号上导致查不到参考路径，统一剥掉
    LEVELS=($(python3 - "$DEMO_DIR/selfcheck/demo_catalog.json" <<'PYTHON' | tr -d '\r'
import json, sys
for mission in json.load(open(sys.argv[1], encoding='utf-8')):
    if mission.get('scene') == 'res://scenes/game/level.tscn':
        print(mission['id'])
PYTHON
    ))
fi
echo "------------------------------------------------------------"
echo "▶ 可通关性（${LEVELS[*]}，每关最多 $TRIES 次尝试）"

for level in "${LEVELS[@]}"; do
    shots="$SHOTS_OVERRIDE"
    [ -z "$shots" ] && shots="$(shots_for_level "$level")"
    if [ -z "$shots" ]; then
        echo "  ✗ 第 $level 封密信没有参考路径（selfcheck/arena.json）"
        FAIL=1
        continue
    fi
    log="$HOME/logs/level$level.log"
    "$GODOT_BIN" --headless --path "$DEMO_DIR" res://scenes/debug/auto_play.tscn \
        -- "--level=$level" "--shots=$shots" "--tries=$TRIES" > "$log" 2>&1 &
done
wait

for level in "${LEVELS[@]}"; do
    log="$HOME/logs/level$level.log"
    [ -f "$log" ] || continue
    outcome="$(grep -m1 '^OUTCOME' "$log")"
    if printf '%s' "$outcome" | grep -q '"won":true'; then
        echo "  ✓ 第 $level 封密信：$outcome"
    else
        FAIL=1
        echo "  ✗ 第 $level 封密信未达成：${outcome:-（没有输出，可能超时）}"
        grep -E '^    ' "$log" | tail -6 | sed 's/^/      /'
    fi
    if grep -qE '^SCRIPT ERROR|^ERROR' "$log"; then
        FAIL=1
        echo "  ✗ 第 $level 封密信运行期间出现引擎报错："
        grep -E '^SCRIPT ERROR|^ERROR' "$log" | sort -u | head -3 | sed 's/^/      /'
    fi
done

echo "------------------------------------------------------------"
if [ "$FAIL" = "0" ]; then
    echo "✅ 全部通过：静态自检 + ${#LEVELS[@]} 关可通关性"
else
    echo "❌ 有检查未通过（日志在 $HOME/logs/）" >&2
fi
exit $FAIL
