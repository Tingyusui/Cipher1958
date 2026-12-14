#!/usr/bin/env bash
# 在 macOS 上交叉导出。所有包解压并验证成功后，才将整批产物移入发行目录。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
. "$ROOT/tools/godot-bin.sh"
GODOT_BIN="$(godot_find_bin "$ROOT")" || { godot_usage_error; exit 1; }
[[ "$(uname -s)" == Darwin ]] || { echo '整批导出需要 macOS 的 codesign 和 ditto' >&2; exit 1; }
node tools/mission-catalog-check.js
VERSION="$(node -p 'require("./package.json").version')"
PROJECT="$ROOT/cipher-1958"
grep -Fxq "config/version=\"$VERSION\"" "$PROJECT/project.godot" || {
    echo '请先统一 package.json 和 project.godot 的版本号' >&2; exit 1;
}
ENGINE="$("$GODOT_BIN" --version)"
case "$ENGINE" in
    4.7.2.stable.mono.*) template_dir=4.7.2.stable.mono ;;
    4.7.2.stable.*) template_dir=4.7.2.stable ;;
    *) echo "需要 Godot 4.7.2 stable，当前为 $ENGINE" >&2; exit 1 ;;
esac

mkdir -p "$ROOT/build/releases"
DEST="$ROOT/build/releases/$VERSION"
if [[ -e "$DEST" ]]; then DEST="$DEST-$(date +%Y%m%d-%H%M%S)"; fi
work="$(mktemp -d "$ROOT/build/.release.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT
mkdir "$work/out" "$work/notices" "$work/probe"
export COPYFILE_DISABLE=1

# 可直接使用官方标准模板归档。按需解压，既不覆盖编辑器设置，也不安装全局模板。
if [[ -n "${GODOT_TEMPLATE_ARCHIVE:-}" ]]; then
    digest="$(shasum -a 256 "$GODOT_TEMPLATE_ARCHIVE" | cut -d ' ' -f1)"
    [[ "$digest" == f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011 ]] || {
        echo 'Godot 4.7.2 标准模板 SHA-256 不匹配' >&2; exit 1;
    }
    export HOME="$work/home"
    templates="$HOME/Library/Application Support/Godot/export_templates/$template_dir"
    mkdir -p "$templates"
    unzip -jq "$GODOT_TEMPLATE_ARCHIVE" templates/version.txt templates/macos.zip \
        'templates/windows_release_x86_64*.exe' templates/linux_release.x86_64 \
        templates/linux_release.arm64 -d "$templates"
fi

# 引擎遇到脚本解析错误有时仍返回 0，须同时检查日志和入口探针的成功标志。
run_godot() {
    if ! "$GODOT_BIN" --headless "$@" > "$work/godot.log" 2>&1 ||
        grep -Eq '(SCRIPT ERROR|ERROR):' "$work/godot.log"; then
        cat "$work/godot.log" >&2
        exit 1
    fi
}

verify_pack() (
    cd "$work/probe"
    export HOME="$work/probe"
    local pack="$1" key
    run_godot --main-pack "$pack" --quit-after 180 -- --probe-entry
    grep -Fxq 'ENTRY_OK res://scenes/menu/main_menu.tscn' "$work/godot.log" || {
        cat "$work/godot.log" >&2; exit 1;
    }
    while IFS= read -r key; do
        run_godot --main-pack "$pack" --quit-after 180 -- "--probe-mission=$key"
        grep -Fxq "MISSION_OK $key" "$work/godot.log" || {
            cat "$work/godot.log" >&2; exit 1;
        }
    done < "$work/keys"
    echo "✓ 书桌与 $(wc -l < "$work/keys" | tr -d ' ') 项发行任务首帧"
)

node -e 'for (const key of require("./cipher-1958/missions/release_order.json")) console.log(key)' > "$work/keys"
# 新检出时，Godot 在首轮纹理导入前就会读取项目主题。建好缓存后再严格检查。
if [[ ! -d "$PROJECT/.godot/imported" ]]; then
    "$GODOT_BIN" --headless --path "$PROJECT" --import > "$work/initial-import.log" 2>&1 || {
        cat "$work/initial-import.log" >&2; exit 1;
    }
fi
run_godot --path "$PROJECT" --import
run_godot --path "$PROJECT" --script "$ROOT/tools/godot-licenses.gd" -- "$work/notices/Godot.txt"
test -s "$work/notices/Godot.txt"
cp LICENSE "$work/notices/LICENSE.txt"
cp "$PROJECT"/assets/fonts/{OFL,DeskKai-NOTICE}.txt "$work/notices/"
printf '%s\n' '郭沫若书法字体 · Guo Moruo Calligraphy 2.001' \
    '(c) Copyright SCF 2009-2015' '游戏标题使用该字体的裁剪子集。' > "$work/notices/Calligraphy.txt"
sed 's|(../../missions/rongjin/first-class/README.md#音频)|(#素材出处)|' \
    "$PROJECT/assets/audio/README.md" > "$work/notices/Audio.md"
sed -n '/^### 素材出处/,/^## 验证/{ /^## 验证/!p; }' \
    "$PROJECT/missions/rongjin/first-class/README.md" >> "$work/notices/Audio.md"

build_target() {
    local preset="$1" platform="$2" ext="$3" launch="$4"
    local name="Cipher1958-$VERSION-$platform"
    local stage="$work/$name" unpack="$work/check/$name" bin="Cipher1958.$ext"
    mkdir -p "$stage" "$work/check"
    echo "▶ $preset"
    run_godot --path "$PROJECT" --export-release "$preset" "$stage/$bin"
    cp -R "$work/notices" "$stage/Notices"
    printf '密信·1958  %s  %s\n\n请先完整解压。%s\n\n主线完成第三封和第六封后，回书桌查收支线来信。\n点开公文包可翻阅档案、查看勋章和重玩任务。\n\n项目、引擎、字体及音频说明见 Notices 文件夹。\n' \
        "$VERSION" "$platform" "$launch" > "$stage/README.txt"
    case "$ext" in
        app|exe)
            ditto -c -k --norsrc --noextattr --keepParent "$stage" "$work/out/$name.zip"
            ditto -x -k "$work/out/$name.zip" "$work/check"
            ;;
        *)
            tar -czf "$work/out/$name.tar.gz" -C "$work" "$name"
            tar -xzf "$work/out/$name.tar.gz" -C "$work/check"
            ;;
    esac
    if [[ "$ext" == app ]]; then
        codesign --verify --strict --deep --all-architectures "$unpack/$bin"
        lipo -verify_arch arm64 "$unpack/$bin/Contents/MacOS/密信·1958"
        lipo -verify_arch x86_64 "$unpack/$bin/Contents/MacOS/密信·1958"
        verify_pack "$unpack/$bin/Contents/Resources/密信·1958.pck"
    else
        case "$ext" in
            exe) file "$unpack/$bin" | grep -Eq 'PE32\+.*x86-64' ;;
            x86_64) test -x "$unpack/$bin"; file "$unpack/$bin" | grep -Eq 'ELF 64-bit.*x86-64' ;;
            arm64) test -x "$unpack/$bin"; file "$unpack/$bin" | grep -Eq 'ELF 64-bit.*aarch64' ;;
        esac
        verify_pack "$unpack/Cipher1958.pck"
    fi
}

build_target macOS macos-universal app '打开 Cipher1958.app。应用使用本地临时签名，尚未通过 Apple 公证。'
build_target 'Windows Desktop' windows-x86_64 exe '双击 Cipher1958.exe，并保留同目录的 Cipher1958.pck。程序未签名。'
build_target 'Linux x86_64' linux-x86_64 x86_64 '在解压目录运行 ./Cipher1958.x86_64，保留同目录的 Cipher1958.pck。'
build_target 'Linux arm64' linux-arm64 arm64 '在解压目录运行 ./Cipher1958.arm64，保留同目录的 Cipher1958.pck。'

(cd "$work/out" && shasum -a 256 ./*.zip ./*.tar.gz > SHA256SUMS.txt && shasum -a 256 -c SHA256SUMS.txt)
mv "$work/out" "$DEST"
echo "✓ $DEST"
