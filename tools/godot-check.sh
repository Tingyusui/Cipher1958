#!/usr/bin/env bash
#
# Godot 4.7.2 静态检查（不做实机运行测试）
#
# 为什么需要这个脚本：
#   1. `godot --check-only` **必须**配合 `--script` 使用；不带 `--script` 时
#      `--check-only` 会一直挂着不退出（已实测）。
#   2. 退出码跨平台不一致（macOS 上有解析错误仍返回 0，Windows 4.7.2 返回 1），
#      所以判定以「报错文本」为准，退出码只作兜底。
#   3. `--check-only --script` 不扫工程里的 `class_name` 声明，全局类名会报
#      「Identifier not declared」；也看不到 autoload 单例名。所以本脚本跑两轮：
#        第一轮：逐脚本 `--check-only`（能给出精确的文件:行号与类型错误）
#        第二轮：生成临时探针，在带 autoload 的完整工程上下文里逐个 `load` 脚本
#      两轮互补，覆盖 class_name 与 autoload 两种上下文差异。
#
# `--check-only` 只做解析与编译，**不会**执行 `_init` / `_ready`（已用探针脚本实测）；
# 第二轮的探针只调用 `ResourceLoader.load`，不实例化节点、不进入任何场景。
# 因此整条链路都是静态检查，不违反「不做实机运行测试」。
#
# 用法：
#   tools/godot-check.sh                          # 检查 cipher-1958-demo 全部 .gd
#   tools/godot-check.sh cipher-1958-demo/scripts/engine/simulation.gd
#   tools/godot-check.sh --project cipher-1958    # 检查另一个工程
#
# 退出码：0 = 全部通过；1 = 有脚本未通过解析 / 编译检查，或环境缺失。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_DIR="$ROOT/cipher-1958-demo"

# Godot 会往 user:// 写日志；沙箱下 HOME 可能不可写，挪到临时目录避免噪音
export HOME="${GODOT_CHECK_HOME:-/tmp/godot-check-home}"
mkdir -p "$HOME"

# 可执行文件位置由 Windows / macOS 共用的一套规则决定（见 tools/godot-bin.sh）
. "$(dirname "${BASH_SOURCE[0]}")/godot-bin.sh"
GODOT_BIN="$(godot_find_bin "$ROOT")" || { godot_usage_error; exit 1; }

# ---- 参数解析 ----
FILES=()
while [ $# -gt 0 ]; do
    case "$1" in
        --project)
            shift
            PROJECT_DIR="$ROOT/${1:?--project 需要目录名}"
            shift
            ;;
        -h|--help)
            sed -n '2,22p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *)
            FILES+=("$1")
            shift
            ;;
    esac
done

if [ ! -f "$PROJECT_DIR/project.godot" ]; then
    echo "✗ 不是 Godot 工程目录（缺少 project.godot）：$PROJECT_DIR" >&2
    exit 1
fi

# ---- 收集待检文件（统一转成绝对路径）----
if [ ${#FILES[@]} -eq 0 ]; then
    while IFS= read -r f; do FILES+=("$f"); done < <(find "$PROJECT_DIR" -name '*.gd' -not -path '*/.godot/*' | sort)
else
    RESOLVED=()
    for f in "${FILES[@]}"; do
        if [ -f "$f" ]; then
            RESOLVED+=("$(cd "$(dirname "$f")" && pwd)/$(basename "$f")")
        elif [ -f "$PROJECT_DIR/$f" ]; then
            RESOLVED+=("$PROJECT_DIR/$f")
        else
            echo "✗ 文件不存在：$f" >&2
            exit 1
        fi
    done
    FILES=("${RESOLVED[@]}")
fi

if [ ${#FILES[@]} -eq 0 ]; then
    echo "✗ 没有找到任何 .gd 文件" >&2
    exit 1
fi

for abs in "${FILES[@]}"; do
    case "$abs" in
        "$PROJECT_DIR"/*) ;;
        *) echo "✗ 不在工程目录内：$abs" >&2; exit 1 ;;
    esac
done

VERSION="$("$GODOT_BIN" --version 2>/dev/null | head -1)"
echo "Godot 静态检查 · $VERSION"
echo "工程：${PROJECT_DIR#$ROOT/}    脚本数：${#FILES[@]}"

# ---- 本工程登记了哪些 autoload 单例 ----
# 第一轮是「裸上下文」：autoload 单例名（Game / Save / Sfx / ...）必然解析不到，
# 这类报错交给第二轮（带完整工程上下文）复核，避免误报成缺陷。
AUTOLOADS="$(sed -n '/^\[autoload\]/,/^\[/p' "$PROJECT_DIR/project.godot" \
    | grep -E '^[A-Za-z_][A-Za-z0-9_]*=' | cut -d= -f1 | tr '\n' '|' | sed 's/|$//')"
[ -z "$AUTOLOADS" ] && AUTOLOADS='__no_autoload__'

# ---- class_name 全局类缓存 ----
# 第一轮的 `--check-only --script` 依赖 `.godot/global_script_class_cache.cfg`。
# 判断要不要补跑 `--import`（约 1.5 秒）：只要有任一 .gd 比这份缓存新，缓存就已过期。
# 用 find -newer 而不是 stat：`stat -f` 是 BSD 语法，Git Bash 的 GNU stat 会把 -f
# 当成「显示文件系统信息」并正常退出，从而静默拿到错的指纹。
CLASS_CACHE="$PROJECT_DIR/.godot/global_script_class_cache.cfg"
NEEDS_IMPORT=1
if [ -f "$CLASS_CACHE" ] && [ -z "$(find "$PROJECT_DIR" -name '*.gd' -not -path '*/.godot/*' -newer "$CLASS_CACHE" | head -1)" ]; then
    NEEDS_IMPORT=0
fi
if [ "$NEEDS_IMPORT" = 1 ]; then
    echo "（刷新 class_name 全局类缓存…）"
    if ! "$GODOT_BIN" --headless --path "$PROJECT_DIR" --import >/dev/null 2>&1; then
        echo "⚠ --import 未成功，class_name 可能解析不到" >&2
    fi
fi

echo "----------------------------------------------------------------------"
echo "第一轮 · 逐脚本 --check-only"

FAIL=0
DEFERRED=()
for abs in "${FILES[@]}"; do
    res="res://${abs#"$PROJECT_DIR"/}"
    out="$("$GODOT_BIN" --headless --path "$PROJECT_DIR" --check-only --script "$res" 2>&1)"
    code=$?

    # 判定顺序：先看报错文本，最后才看退出码。
    # 裸上下文里 autoload 单例名（Game / Save / Sfx / ThemeSetup）必然解析不到，
    # 这类脚本要交给第二轮复核；若先按退出码判失败，就会把它们误报成缺陷
    # ——Windows 上 Godot 正是带这类错误返回 1 的。
    if printf '%s' "$out" | grep -qE 'SCRIPT ERROR|Parse Error|Failed to load script|Compile Error'; then
        # 报出来的全是本工程的 autoload 单例名 → 交给第二轮判定
        unknown="$(printf '%s' "$out" | grep -oE 'Identifier not found: [A-Za-z_][A-Za-z0-9_]*' \
            | sed 's/Identifier not found: //' | sort -u)"
        others="$(printf '%s' "$out" | grep -E 'SCRIPT ERROR|Parse Error|Compile Error' \
            | grep -vE "Identifier not found: ($AUTOLOADS)" \
            | grep -v 'Failed to compile depended scripts' | grep -c . || true)"
        if [ -n "$unknown" ] && [ "$others" -eq 0 ] \
            && [ -z "$(printf '%s\n' "$unknown" | grep -vE "^($AUTOLOADS)$")" ]; then
            DEFERRED+=("$res")
            continue
        fi
        echo "✗ $res"
        printf '%s\n' "$out" | grep -vE '^\s*$|^Godot Engine v' | sed 's/^/    /'
        FAIL=1
    elif [ $code -ne 0 ]; then
        # 没有可识别的报错行却是非 0 退出：拿不准，保守判失败并把原始输出贴出来
        echo "✗ $res（退出码 $code，未识别到报错明细）"
        printf '%s\n' "$out" | grep -vE '^\s*$|^Godot Engine v' | sed 's/^/    /'
        FAIL=1
    else
        echo "✓ $res"
    fi
done

# ---- 第二轮：带 autoload 的完整上下文复核 ----
echo "----------------------------------------------------------------------"
echo "第二轮 · 完整工程上下文加载（含 autoload）"

PROBE_REL="scripts/_static_check_probe.gd"
PROBE_ABS="$PROJECT_DIR/$PROBE_REL"
cleanup() { rm -f "$PROBE_ABS" "$PROBE_ABS.uid"; }
trap cleanup EXIT

{
    echo 'extends SceneTree'
    echo ''
    echo '# 由 tools/godot-check.sh 生成的临时探针，检查完即删。'
    echo 'const PATHS: PackedStringArray = ['
    for abs in "${FILES[@]}"; do
        echo "	\"res://${abs#"$PROJECT_DIR"/}\","
    done
    echo ']'
    echo ''
    echo 'func _initialize() -> void:'
    echo '	var failed := 0'
    echo '	for p in PATHS:'
    echo '		var res: Resource = ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_IGNORE)'
    echo '		if res == null:'
    echo '			print("PROBE_FAIL ", p)'
    echo '			failed += 1'
    echo '	print("PROBE_DONE failed=", failed)'
    echo '	quit(1 if failed > 0 else 0)'
} > "$PROBE_ABS"

PROBE_OUT="$("$GODOT_BIN" --headless --path "$PROJECT_DIR" --script "res://$PROBE_REL" 2>&1)"
if printf '%s' "$PROBE_OUT" | grep -q 'PROBE_DONE failed=0'; then
    echo "✓ ${#FILES[@]} 个脚本全部加载通过（含 $(printf '%s\n' "${DEFERRED[@]:-}" | grep -c 'res://' || true) 个依赖 autoload 的脚本）"
else
    FAIL=1
    echo "✗ 有脚本在完整上下文下仍无法编译："
    printf '%s\n' "$PROBE_OUT" | grep -E 'SCRIPT ERROR|Parse Error|Compile Error|PROBE_FAIL|Failed to load' | sed 's/^/    /'
fi

if [ ${#DEFERRED[@]} -gt 0 ]; then
    echo "  （第一轮对以下脚本只报了 autoload 名解析不到，已由第二轮复核：${DEFERRED[*]}）"
fi

echo "----------------------------------------------------------------------"
if [ $FAIL -eq 0 ]; then
    echo "✅ 全部通过：${#FILES[@]} 个脚本无解析 / 类型 / 编译错误"
else
    echo "❌ 存在未通过的脚本，见上方 ✗ 标记" >&2
fi
exit $FAIL
