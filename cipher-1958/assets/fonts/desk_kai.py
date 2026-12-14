"""Check the bundled fallback font, or rebuild it from LXGW WenKai Regular 1.530."""
import argparse
from hashlib import sha256
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont


HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1]
OUTPUT = HERE / "DeskKai-Regular.ttf"
LICENSE = HERE / "OFL.txt"
SOURCE_SHA256 = "2d73eea94ad808999d90c0000c239a84a33b09d4bc6ab6c5b8bbf1eda8a7fc8b"


def required_characters():
    chars = {chr(i) for i in range(32, 127)}
    chars.update("★☆←→↑↓√×÷±—–…·／、：（）【】「」『』“”’‘，。；！？％　")
    for path in PROJECT.rglob("*"):
        if path.suffix in {".gd", ".tscn", ".json", ".tres", ".godot"} and ".godot" not in path.parts:
            chars.update(path.read_text(encoding="utf-8"))
    return chars - set("\n\r\t")


def check_coverage(font, chars):
    missing = chars - set(map(chr, font.getBestCmap()))
    if missing:
        raise SystemExit("缺少字形 " + "".join(sorted(missing)))


def rebuild(source, chars):
    if sha256(source.read_bytes()).hexdigest() != SOURCE_SHA256:
        raise SystemExit("请使用说明中指定的 1.530 Regular 原文件")
    license_text = LICENSE.read_text(encoding="utf-8")
    with TTFont(source, recalcTimestamp=False) as font:
        check_coverage(font, chars)
        copyright_lines = font["name"].getDebugName(0).splitlines()
        if not all(line in license_text for line in copyright_lines):
            raise SystemExit("原字体版权与 OFL.txt 不符")
        options = subset.Options()
        options.name_IDs = [0, 2, 5, 8, 9, 11, 12, 14]
        subsetter = subset.Subsetter(options=options)
        subsetter.populate(text="".join(sorted(chars)))
        subsetter.subset(font)
        names = {1: "Desk Kai", 3: "DeskKai-Regular:1.530", 4: "Desk Kai Regular",
                 6: "DeskKai-Regular", 13: license_text}
        for name_id, text in names.items():
            font["name"].setName(text, name_id, 3, 1, 0x409)
        font.save(OUTPUT)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, help="Rebuild from this original TTF before checking")
    arguments = parser.parse_args()
    required = required_characters()
    if arguments.source:
        rebuild(arguments.source, required)
    with TTFont(OUTPUT) as bundled:
        check_coverage(bundled, required)
        if bundled["name"].getDebugName(13) != LICENSE.read_text(encoding="utf-8"):
            raise SystemExit("字体未完整嵌入 OFL.txt")
    print(f"Desk Kai 已覆盖 {len(required)} 个字符")
