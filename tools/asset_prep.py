#!/usr/bin/env python3
"""《密信·1958》美术素材一次性预处理：抠底 / 去水印 / 裁剪 / 缩放。

用法：
    python3 tools/asset_prep.py <src.png> <dst.png> [--key white|magenta] [--width N]

- 不指定 --key：仅裁掉右下角「Qoder AI 生成」水印带（底边 6.5%），原样落盘；
- --key white   ：近白像素抠成透明（信封 / 公文包 / 铜钱这类深色主体适用）；
- --key magenta ：纯品红底抠成透明（浅色主体如纸屑、玉珠适用）；
- --key auto    ：取四角中位色当背景，按色距抠透明（背景色不纯时用，如偏粉的品红）；
- 抠底后自动裁到内容包围盒（四周留 2% 边距），再按 --width 等比缩小；
- --crop P      ：四边各内裁 P%（去掉白边的全出血图用）。

依赖：Pillow（pip3 install --user Pillow）。
"""
import sys

from PIL import Image

WATERMARK_BAND = 0.10   # 右下角水印占据的底部高度比例
WATERMARK_LEFT = 0.68   # 水印带的左边界（只涂右下角，避免误伤主体）


def corner_color(img: Image.Image):
    """四角 4% 区域的中位色，当作背景色。"""
    w, h = img.size
    px = img.load()
    sw, sh = max(2, int(w * 0.04)), max(2, int(h * 0.04))
    samples = []
    for cx, cy in [(0, 0), (w - sw, 0), (0, h - sh), (w - sw, h - sh)]:
        for y in range(cy, cy + sh):
            for x in range(cx, cx + sw):
                samples.append(px[x, y][:3])
    samples.sort(key=lambda c: sum(c))
    mid = samples[len(samples) // 2]
    return (int(mid[0]), int(mid[1]), int(mid[2]))


def strip_watermark(img: Image.Image, fill) -> Image.Image:
    """把右下角水印带涂成底色（抠底模式下涂背景色，否则整带裁掉由调用方决定）。"""
    w, h = img.size
    px = img.load()
    y0 = int(h * (1.0 - WATERMARK_BAND))
    x0 = int(w * WATERMARK_LEFT)
    for y in range(y0, h):
        for x in range(x0, w):
            px[x, y] = fill
    return img


def crop_watermark_band(img: Image.Image) -> Image.Image:
    w, h = img.size
    return img.crop((0, 0, w, int(h * (1.0 - WATERMARK_BAND))))


def smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def key_white(img: Image.Image) -> Image.Image:
    img = strip_watermark(img.convert("RGBA"), (255, 255, 255, 255))
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            whiteness = min(r, g, b)
            alpha = 1.0 - smoothstep(218.0, 244.0, float(whiteness))
            px[x, y] = (r, g, b, int(round(a * alpha)))
    return img


def key_magenta(img: Image.Image) -> Image.Image:
    img = strip_watermark(img.convert("RGBA"), (255, 0, 255, 255))
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            # 与品红的色度距离：品红 = 红蓝高、绿低
            magenta_score = min(r, b) - g
            alpha = 1.0 - smoothstep(120.0, 200.0, float(magenta_score))
            if alpha < 1.0 and alpha > 0.0:
                # 半透明边上去紫：把残留品红往中性灰拉
                spill = (1.0 - alpha) * 0.6
                g = int(g + (min(r, b) - g) * spill)
            px[x, y] = (r, g, b, int(round(a * alpha)))
    return img


def key_auto(img: Image.Image) -> Image.Image:
    img = img.convert("RGBA")
    bg = corner_color(img)
    img = strip_watermark(img, (bg[0], bg[1], bg[2], 255))
    # 背景属于品红家族时，连「暗品红投影」也一起抠（AI 图常在品红底上再画深色投影）
    bg_magenta_family = (min(bg[0], bg[2]) - bg[1]) > 15
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            magenta_score = min(r, b) - g
            # 暗部投影颜色发浑，改用相对比例判「这是品红底上的投影」
            is_shadow = max(r, g, b) < 150 and magenta_score > max(r, g, b) * 0.10
            if bg_magenta_family and (magenta_score > 12 or is_shadow):
                px[x, y] = (r, g, b, 0)
                continue
            dist = ((r - bg[0]) ** 2 + (g - bg[1]) ** 2 + (b - bg[2]) ** 2) ** 0.5
            alpha = smoothstep(28.0, 72.0, dist)
            if 0.0 < alpha < 1.0:
                # 半透明边上去除背景溢色：往「与背景无关」的方向拉回
                spill = 1.0 - alpha
                r = int(r + (r - bg[0]) * spill * 0.4)
                g = int(g + (g - bg[1]) * spill * 0.4)
                b = int(b + (b - bg[2]) * spill * 0.4)
            px[x, y] = (r, g, b, int(round(a * alpha)))
    return img


def autocrop(img: Image.Image) -> Image.Image:
    bbox = img.getchannel("A").getbbox()
    if bbox is None:
        return img
    w, h = img.size
    margin_x = int(w * 0.02)
    margin_y = int(h * 0.02)
    left = max(0, bbox[0] - margin_x)
    top = max(0, bbox[1] - margin_y)
    right = min(w, bbox[2] + margin_x)
    bottom = min(h, bbox[3] + margin_y)
    return img.crop((left, top, right, bottom))


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__)
        return 1
    src, dst = sys.argv[1], sys.argv[2]
    key = None
    width = None
    crop = 0.0
    args = sys.argv[3:]
    while args:
        flag = args.pop(0)
        if flag == "--key":
            key = args.pop(0)
        elif flag == "--width":
            width = int(args.pop(0))
        elif flag == "--crop":
            crop = float(args.pop(0)) / 100.0
        else:
            print("未知参数: %s" % flag)
            return 1

    img = Image.open(src)
    if crop > 0.0:
        w, h = img.size
        img = img.crop((int(w * crop), int(h * crop), int(w * (1.0 - crop)), int(h * (1.0 - crop))))
    if key == "white":
        img = autocrop(key_white(img))
    elif key == "magenta":
        img = autocrop(key_magenta(img))
    elif key == "auto":
        img = autocrop(key_auto(img))
    else:
        img = crop_watermark_band(img.convert("RGB"))

    if width is not None and img.size[0] > width:
        ratio = width / float(img.size[0])
        img = img.resize((width, int(round(img.size[1] * ratio))), Image.LANCZOS)

    img.save(dst)
    print("%s -> %s  %dx%d  %s" % (src, dst, img.size[0], img.size[1], img.mode))
    return 0


if __name__ == "__main__":
    sys.exit(main())
