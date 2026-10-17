#!/usr/bin/env node
/**
 * 补字预览渲染（零依赖）：直接把 TTF 字形轮廓光栅化成 PNG，
 * 不经过浏览器/CSS，所见即字体数据本身。
 *
 *   node tools/font-preview.js                      # 逐字一行：拼合结果 + 各供体（带 1/4 网格线与取件框）
 *   node tools/font-preview.js --font x.ttf 密信年  # 渲染指定字体与字串（整行混排）
 *   node tools/font-preview.js --only 年难          # 只看 spec 里指定的几个字
 *
 * 光栅化：轮廓二次曲线压平为折线，非零环绕规则扫描线填充，4x 超采样抗锯齿。
 * PNG 写出：IHDR + IDAT(zlib deflate) + IEND，手写 CRC32。
 */
'use strict';

const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const fc = require('./font-compose.js');

/* ---------------- PNG 写出 ---------------- */

const CRC_TABLE = (() => {
    const t = new Uint32Array(256);
    for (let n = 0; n < 256; n++) {
        let c = n;
        for (let k = 0; k < 8; k++) c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1);
        t[n] = c >>> 0;
    }
    return t;
})();

function crc32(buf) {
    let c = 0xffffffff;
    for (let i = 0; i < buf.length; i++) c = CRC_TABLE[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
    return (c ^ 0xffffffff) >>> 0;
}

function pngChunk(type, data) {
    const out = Buffer.alloc(12 + data.length);
    out.writeUInt32BE(data.length, 0);
    out.write(type, 4, 'latin1');
    data.copy(out, 8);
    out.writeUInt32BE(crc32(out.subarray(4, 8 + data.length)), 8 + data.length);
    return out;
}

function encodePng(width, height, gray) {
    const ihdr = Buffer.alloc(13);
    ihdr.writeUInt32BE(width, 0);
    ihdr.writeUInt32BE(height, 4);
    ihdr.writeUInt8(8, 8);
    ihdr.writeUInt8(0, 9);
    const raw = Buffer.alloc((width + 1) * height);
    for (let y = 0; y < height; y++) {
        raw[y * (width + 1)] = 0;
        raw.set(gray.subarray(y * width, (y + 1) * width), y * (width + 1) + 1);
    }
    return Buffer.concat([
        Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
        pngChunk('IHDR', ihdr),
        pngChunk('IDAT', zlib.deflateSync(raw, { level: 6 })),
        pngChunk('IEND', Buffer.alloc(0))
    ]);
}

/* ---------------- 光栅化 ---------------- */

const SS = 4;                                              // 超采样

/** 字形压平为多边形列表 */
function polysOf(path) {
    const polys = [];
    for (const c of path.contours) {
        const poly = fc.flattenContour(path, c, 16);
        if (poly.length >= 3) polys.push(poly);
    }
    return polys;
}

/**
 * 把一组多边形光栅化到超采样画布。
 * (ox,oy,pixelSize) 为输出像素格子；frame 决定字体单位 -> 像素的映射。
 * value 为填充增量（累加式，便于灰度叠加）。
 */
function rasterPolys(hi, W, H, polys, frame, ox, oy, pixelSize, value) {
    const scale = (pixelSize * SS) / Math.max(frame.x1 - frame.x0, frame.y1 - frame.y0);
    const mapX = (x) => ox * SS + (x - frame.x0) * scale;
    const mapY = (y) => oy * SS + (frame.y1 - y) * scale;
    const edges = [];
    for (const poly of polys) {
        for (let i = 0; i < poly.length; i++) {
            const a = poly[i], b = poly[(i + 1) % poly.length];
            const ax = mapX(a.x), ay = mapY(a.y), bx = mapX(b.x), by = mapY(b.y);
            if (Math.abs(ay - by) < 1e-9) continue;
            if (ay < by) edges.push({ x0: ax, y0: ay, x1: bx, y1: by, w: 1 });
            else edges.push({ x0: bx, y0: by, x1: ax, y1: ay, w: -1 });
        }
    }
    const x0 = Math.max(0, Math.floor(ox * SS));
    const x1 = Math.min(W * SS, Math.ceil((ox + pixelSize) * SS));
    const y0 = Math.max(0, Math.floor(oy * SS));
    const y1 = Math.min(H * SS, Math.ceil((oy + pixelSize) * SS));
    for (let sy = y0; sy < y1; sy++) {
        const yc = sy + 0.5;
        const hits = [];
        for (const e of edges) {
            if (yc < e.y0 || yc >= e.y1) continue;
            const t = (yc - e.y0) / (e.y1 - e.y0);
            hits.push({ x: e.x0 + t * (e.x1 - e.x0), w: e.w });
        }
        hits.sort((a, b) => a.x - b.x);
        let wind = 0;
        let runStart = 0;
        for (const h of hits) {
            const prev = wind;
            wind += h.w;
            if (prev === 0 && wind !== 0) runStart = h.x;
            else if (prev !== 0 && wind === 0) {
                const xs = Math.max(x0, Math.ceil(runStart - 0.5));
                const xe = Math.min(x1, Math.floor(h.x + 0.5));
                for (let sx = xs; sx < xe; sx++) hi[sy * W * SS + sx] += value;
            }
        }
    }
}

/** 画矩形边框（调参辅助线），thickness 为超采样像素 */
function strokeRect(hi, W, rect, thickness, value) {
    const [x0, y0, x1, y1] = rect.map(v => Math.round(v * SS));
    for (let y = y0; y <= y1; y++) {
        for (let x = x0; x <= x1; x++) {
            const onEdge = x - x0 < thickness || x1 - x < thickness || y - y0 < thickness || y1 - y < thickness;
            if (onEdge && x >= 0 && y >= 0 && x < W * SS && y < hi.length / (W * SS) * SS) {
                hi[y * W * SS + x] = value;
            }
        }
    }
}

/** 画多边形边框（取件区域叠加显示），坐标已是超采样像素 */
function strokePoly(hi, W, pts, thickness, value) {
    const H = hi.length / (W * SS);
    const drawSeg = (a, b) => {
        const steps = Math.max(Math.abs(b[0] - a[0]), Math.abs(b[1] - a[1]), 1);
        for (let s = 0; s <= steps; s++) {
            const x = Math.round(a[0] + (b[0] - a[0]) * s / steps);
            const y = Math.round(a[1] + (b[1] - a[1]) * s / steps);
            for (let dy = -thickness; dy <= thickness; dy++) {
                for (let dx = -thickness; dx <= thickness; dx++) {
                    const px = x + dx, py = y + dy;
                    if (px >= 0 && py >= 0 && px < W * SS && py < H * SS) hi[py * W * SS + px] = value;
                }
            }
        }
    };
    for (let i = 0; i < pts.length; i++) drawSeg(pts[i], pts[(i + 1) % pts.length]);
}

/** 画浅色网格线：供体 bbox 的 1/4、1/2、3/4（与 pick 分数坐标同基准） */
function gridLines(hi, W, H, x0p, y0p, x1p, y1p, value) {
    for (const f of [0.25, 0.5, 0.75]) {
        const gx = Math.round((x0p + (x1p - x0p) * f) * SS);
        const gy = Math.round((y0p + (y1p - y0p) * f) * SS);
        for (let y = Math.round(y0p * SS); y < Math.round(y1p * SS) && y < H * SS; y++) if (y >= 0 && gx < W * SS) hi[y * W * SS + gx] = value;
        for (let x = Math.round(x0p * SS); x < Math.round(x1p * SS) && x < W * SS; x++) if (x >= 0 && gy < H * SS) hi[gy * W * SS + x] = value;
    }
}

/* ---------------- 主流程 ---------------- */

function main() {
    const argv = process.argv.slice(2);
    let fontPath = path.join(__dirname, '../assets/fonts/郭沫若书法字体-comp.ttf');
    let outPath = path.join(__dirname, 'font-preview.png');
    let text = null;
    let only = null;
    let grid = false;
    let cellPx = 420;
    for (let i = 0; i < argv.length; i++) {
        if (argv[i] === '--font') fontPath = argv[++i];
        else if (argv[i] === '--out') outPath = argv[++i];
        else if (argv[i] === '--only') only = argv[++i];
        else if (argv[i] === '--grid') grid = true;
        else if (argv[i] === '--cell') cellPx = +argv[++i];
        else text = argv[i];
    }
    const src = fs.readFileSync(fontPath);
    const L = fc.readLoca(src);
    const cmap = fc.readCmapMap(src, L.sfnt.tables.get('cmap')).map;
    const pathOf = (ch) => {
        const gid = cmap.get(ch.codePointAt(0));
        return gid ? fc.collectRawPoints(src, L.glyfOff, gid, L) : null;
    };
    // 排版框参照「密」：所有格子共用同一映射，才能看出相对大小与位置
    const frame = fc.glyphBBox(pathOf('密'));

    const RESULT = 220;                                    // 结果格边长
    const DONOR = 200;                                     // 供体格边长
    const PAD = 8;

    if (text && grid) {
        // 大字网格模式：逐字一格，带 bbox 1/4 网格线（供多模态判读笔画位置）
        const chars = [...text];
        const CELL = 420;
        const cols = Math.min(3, chars.length);
        const H = Math.ceil(chars.length / cols) * CELL;
        const W = cols * CELL;
        const hi = new Uint8Array(W * SS * H * SS);
        chars.forEach((ch, i) => {
            const p = pathOf(ch);
            if (!p) return;
            const ox = (i % cols) * CELL, oy = Math.floor(i / cols) * CELL;
            const bb = fc.glyphBBox(p);
            const scale = CELL / Math.max(frame.x1 - frame.x0, frame.y1 - frame.y0);
            const px0 = ox + (bb.x0 - frame.x0) * scale;
            const px1 = ox + (bb.x1 - frame.x0) * scale;
            const py0 = oy + (frame.y1 - bb.y1) * scale;
            const py1 = oy + (frame.y1 - bb.y0) * scale;
            gridLines(hi, W, H, px0, py0, px1, py1, 60);
            strokeRect(hi, W, [px0, py0, px1, py1], 1, 100);
            rasterPolys(hi, W, H, polysOf(p), frame, ox, oy, CELL, 1);
        });
        write(outPath, W, H, hi);
        console.log(`写出 ${outPath}：${chars.join(' ')}`);
        return;
    }

    const rows = [];
    if (text) {
        // 混排模式：一格一字
        const chars = [...text];
        const cols = 5;
        const H = Math.ceil(chars.length / cols) * RESULT;
        const W = cols * RESULT;
        const hi = new Uint8Array(W * SS * H * SS);
        chars.forEach((ch, i) => {
            const p = pathOf(ch);
            if (p) rasterPolys(hi, W, H, polysOf(p), frame, (i % cols) * RESULT, Math.floor(i / cols) * RESULT, RESULT, 1);
        });
        write(outPath, W, H, hi);
        console.log(`写出 ${outPath}：${chars.join(' ')}`);
        return;
    }

    const spec = require('./font-compose.spec.js');
    const entries = spec.chars.filter(e => !only || only.includes(e.char));
    for (const e of entries) {
        // 供体去重（保序），供体本身也可能是先造出来的字（如 那/磨）
        const donors = [...new Set(e.parts.map(p => p.donor))];
        rows.push({ entry: e, donors });
    }

    const W = RESULT + PAD + 6 * (DONOR + PAD);
    const H = rows.length * (RESULT + PAD);
    const hi = new Uint8Array(W * SS * H * SS);

    rows.forEach(({ entry, donors }, r) => {
        const oy = r * (RESULT + PAD);
        // 结果格：直接从 comp 字体读（已是成品字形）
        const rp = pathOf(entry.char);
        if (rp) rasterPolys(hi, W, H, polysOf(rp), frame, 0, oy, RESULT, 1);
        // 供体格：网格线 + 取件框（灰）+ 全字形（黑）
        donors.forEach((d, k) => {
            const ox = RESULT + PAD + k * (DONOR + PAD);
            const dp = pathOf(d);
            if (!dp) return;
            const bb = fc.glyphBBox(dp);
            const scale = DONOR / Math.max(frame.x1 - frame.x0, frame.y1 - frame.y0);
            // 供体 bbox 在格子里的像素范围（供 pick 分数换算）
            const toPixX = (fx) => ox + ((bb.x0 + fx * (bb.x1 - bb.x0)) - frame.x0) * scale;
            const toPixY = (fy) => oy + (frame.y1 - (bb.y0 + fy * (bb.y1 - bb.y0))) * scale;
            gridLines(hi, W, H, toPixX(0), toPixY(0), toPixX(1), toPixY(1), 60);
            const drawRegion = (pk) => {
                if (pk.poly) {
                    strokePoly(hi, W, pk.poly.map(([fx, fy]) => [toPixX(fx) * SS, toPixY(fy) * SS]), 1, 120);
                } else {
                    const xr = pk.x || [0, 1];
                    const yr = pk.y || [0, 1];
                    strokeRect(hi, W, [toPixX(xr[0]), toPixY(yr[1]), toPixX(xr[1]), toPixY(yr[0])], 2, 120);
                }
            };
            for (const part of entry.parts.filter(p => p.donor === d)) {
                if (!part.pick) continue;
                if (part.pick.union) part.pick.union.forEach(drawRegion);
                else drawRegion(part.pick);
            }
            rasterPolys(hi, W, H, polysOf(dp), frame, ox, oy, DONOR, 1);
        });
    });

    write(outPath, W, H, hi);
    console.log(`写出 ${outPath}`);
    rows.forEach(({ entry, donors }) => {
        console.log(`${entry.char}  <=  ${donors.join('、')}（供体格内灰框=取件范围，细线=1/4 网格）`);
    });
}

function write(outPath, W, H, hi) {
    const out = new Uint8Array(W * H);
    for (let y = 0; y < H; y++) {
        for (let x = 0; x < W; x++) {
            let s = 0;
            for (let dy = 0; dy < SS; dy++) for (let dx = 0; dx < SS; dx++) s += hi[(y * SS + dy) * W * SS + x * SS + dx];
            out[y * W + x] = 255 - Math.min(255, Math.round(s / (SS * SS) * 255));
        }
    }
    fs.writeFileSync(outPath, encodePng(W, H, out));
}

main();
