#!/usr/bin/env node
/**
 * 字体补字工具（零依赖，纯 Node 内置模块）：从「郭沫若书法字体」已有字形里提取
 * 部件/笔画，按规格拼出源字体未收录的字，追加进字体，输出补全版。
 *
 *   node tools/font-compose.js                 # fixed.ttf + spec -> -comp.ttf
 *   node tools/font-compose.js --dump 密他挪   # 打印字形轮廓信息（调参用）
 *   node tools/font-compose.js --no-verify     # 跳过自检（不推荐）
 *
 * 造字规格在 tools/font-compose.spec.js，调字只改它：
 *   {
 *     reference: '密',            // 全字框参照：以其包围盒作为新字的排版框
 *     chars: [                    // 数组有序：先造的字可以当后造字的供体
 *       { char: '那', parts: [
 *           { donor: '挪', pick: { x: [0.35, 1] }, dst: [0.2, 0, 1, 1] },
 *           ...
 *       ]},
 *     ]
 *   }
 *   - pick：取件范围。缺省取整字形（保留原始二次曲线）；指定
 *     { x: [lo,hi], y: [lo,hi] }（供体包围盒分数）时压平成折线后按矩形裁剪
 *     ——本字体是自动描摹产物，偏旁常与主体合并成一条轮廓，只能按区域切；
 *     也可用 contours: [i, ...] 先按轮廓序号筛（可叠加裁剪）。
 *   - dst：部件放入排版框的位置，[x0, y0, x1, y1] 分数（y 0 = 框底）。
 *     部件包围盒被仿射映射到该矩形（x/y 独立缩放，正好保留偏旁原有的压缩比）。
 *
 * 与 tools/font-subset.js 的分工：font-subset.js 做减法（裁剪字形），
 * 本工具做加法（追加字形）。本工具**不重排既有字形编号**，所以：
 *   - GSUB / kern 等按字形编号索引的表保持有效，原样保留；
 *   - vhea / vmtx 丢弃：vmtx 条目数与字形数一一对应，新字形没有垂直度量，
 *     留着会让读取方越界（H5/Godot 均横排，用不到）。
 *
 * 写出前自检（verifyFont），任何一项不过都不写文件并以非零码退出：
 *   表目录派生字段、无表越界/重叠、逐表校验和、整文件校验和 0xB1B0AFBA、
 *   loca 单调且末项 = glyf 长度、每个新造码点经新 cmap 解析到非空轮廓、
 *   既有码点抽样解析结果与源字体一致。
 */
'use strict';

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const SFNT_CHECKSUM_MAGIC = 0xb1b0afba;

/* ------------------------------------------------------------------ *
 * sfnt 容器（与 tools/font-subset.js 同源）
 * ------------------------------------------------------------------ */

function readTables(buf) {
    if (buf.length < 12) throw new Error('文件过小，不是有效的 sfnt/TTF');
    const version = buf.readUInt32BE(0);
    const numTables = buf.readUInt16BE(4);
    if (12 + numTables * 16 > buf.length) throw new Error('表目录越界');
    const tables = new Map();
    const order = [];
    for (let i = 0; i < numTables; i++) {
        const o = 12 + i * 16;
        const tag = buf.toString('latin1', o, o + 4);
        const checksum = buf.readUInt32BE(o + 4);
        const offset = buf.readUInt32BE(o + 8);
        const length = buf.readUInt32BE(o + 12);
        if (offset + length > buf.length) {
            throw new Error(`表 ${tag} 越界（offset=${offset} length=${length} filesize=${buf.length}）`);
        }
        tables.set(tag, { tag, checksum, offset, length, data: buf.subarray(offset, offset + length) });
        order.push(tag);
    }
    return { version, numTables, tables, order };
}

function dirFields(numTables) {
    let entrySelector = 0;
    while ((1 << (entrySelector + 1)) <= numTables) entrySelector++;
    const searchRange = (1 << entrySelector) * 16;
    return { entrySelector, searchRange, rangeShift: numTables * 16 - searchRange };
}

function checksumOf(buf, offset, length, nocheckAdj) {
    let s = 0;
    for (let j = 0; j < length; j += 4) {
        let a = buf[offset + j] || 0;
        let b = buf[offset + j + 1] || 0;
        let c = buf[offset + j + 2] || 0;
        let d = buf[offset + j + 3] || 0;
        if (nocheckAdj && j === 8) { a = 0; b = 0; c = 0; d = 0; }
        s = (s + ((((a << 24) >>> 0) + (b << 16) + (c << 8) + d) >>> 0)) >>> 0;
    }
    return s;
}

function buildSfnt(version, tableList) {
    const tables = tableList.slice().sort((a, b) => (a.tag < b.tag ? -1 : a.tag > b.tag ? 1 : 0));
    const numTables = tables.length;
    const dir = dirFields(numTables);

    let offset = 12 + numTables * 16;
    const placed = [];
    for (const t of tables) {
        const length = t.data.length;
        placed.push({ tag: t.tag, offset, length, data: t.data });
        offset += length + ((4 - (length % 4)) % 4);
    }
    const total = offset;
    const out = Buffer.alloc(total);
    out.writeUInt32BE(version >>> 0, 0);
    out.writeUInt16BE(numTables, 4);
    out.writeUInt16BE(dir.searchRange, 6);
    out.writeUInt16BE(dir.entrySelector, 8);
    out.writeUInt16BE(dir.rangeShift, 10);

    const head = placed.find(p => p.tag === 'head');
    for (let i = 0; i < placed.length; i++) {
        const p = placed[i];
        const o = 12 + i * 16;
        out.write(p.tag, o, 4, 'latin1');
        out.writeUInt32BE(0, o + 4);
        out.writeUInt32BE(p.offset, o + 8);
        out.writeUInt32BE(p.length, o + 12);
        p.data.copy(out, p.offset);
    }
    if (head) out.writeUInt32BE(0, head.offset + 8);
    for (let i = 0; i < placed.length; i++) {
        const p = placed[i];
        out.writeUInt32BE(checksumOf(out, p.offset, p.length, p.tag === 'head'), 12 + i * 16 + 4);
    }
    if (head) {
        const sum = checksumOf(out, 0, total, false);
        out.writeUInt32BE((SFNT_CHECKSUM_MAGIC - sum) >>> 0, head.offset + 8);
    }
    return out;
}

/* ------------------------------------------------------------------ *
 * cmap
 * ------------------------------------------------------------------ */

function listCmapSubtables(buf, cmap) {
    const base = cmap.offset;
    const numSub = buf.readUInt16BE(base + 2);
    const out = [];
    for (let i = 0; i < numSub; i++) {
        const rec = base + 4 + i * 8;
        const sub = base + buf.readUInt32BE(rec + 4);
        const format = buf.readUInt16BE(sub);
        let length = 0;
        try {
            if (format === 4) length = buf.readUInt16BE(sub + 2);
            else if (format === 12) length = buf.readUInt32BE(sub + 4);
        } catch (e) { length = 0; }
        out.push({ platform: buf.readUInt16BE(rec), encoding: buf.readUInt16BE(rec + 2), format, offset: sub, length });
    }
    return out;
}

function lookupFormat4(buf, sub, cp) {
    if (cp > 0xffff) return 0;
    const segX2 = buf.readUInt16BE(sub + 6);
    const endO = sub + 14;
    const startO = endO + segX2 + 2;
    const deltaO = startO + segX2;
    const rangeO = deltaO + segX2;
    const seg = segX2 / 2;
    for (let s = 0; s < seg; s++) {
        const end = buf.readUInt16BE(endO + s * 2);
        if (cp > end) continue;
        const start = buf.readUInt16BE(startO + s * 2);
        if (cp < start) return 0;
        const delta = buf.readInt16BE(deltaO + s * 2);
        const ro = buf.readUInt16BE(rangeO + s * 2);
        if (ro === 0) return (cp + delta) & 0xffff;
        const gi = rangeO + s * 2 + ro + (cp - start) * 2;
        if (gi + 2 > buf.length) return 0;
        const g = buf.readUInt16BE(gi);
        return g === 0 ? 0 : (g + delta) & 0xffff;
    }
    return 0;
}

function readCmapMap(buf, cmap) {
    const subs = listCmapSubtables(buf, cmap);
    const pick = subs.find(s => s.platform === 3 && s.encoding === 1 && s.format === 4)
        || subs.find(s => s.platform === 0 && s.format === 4);
    if (!pick) throw new Error('未找到可用的 Unicode cmap 子表（Windows (3,1) format 4）');
    const sub = pick.offset;
    const segX2 = buf.readUInt16BE(sub + 6);
    const endO = sub + 14;
    const startO = endO + segX2 + 2;
    const deltaO = startO + segX2;
    const rangeO = deltaO + segX2;
    const seg = segX2 / 2;
    const map = new Map();
    for (let s = 0; s < seg; s++) {
        const end = buf.readUInt16BE(endO + s * 2);
        const start = buf.readUInt16BE(startO + s * 2);
        const delta = buf.readInt16BE(deltaO + s * 2);
        const ro = buf.readUInt16BE(rangeO + s * 2);
        if (start === 0xffff) continue;
        for (let c = start; c <= end; c++) {
            let g;
            if (ro === 0) {
                g = (c + delta) & 0xffff;
            } else {
                const gi = rangeO + s * 2 + ro + (c - start) * 2;
                if (gi + 2 > buf.length) continue;
                g = buf.readUInt16BE(gi);
                if (g !== 0) g = (g + delta) & 0xffff;
            }
            if (g !== 0) map.set(c, g);
        }
    }
    return { map, subtable: pick, subtables: subs };
}

function buildCmapFormat4(entries) {
    const runs = [];
    for (const e of entries) {
        const last = runs[runs.length - 1];
        if (last && e.cp === last.end + 1 && e.gid === last.gid + (e.cp - last.start)) {
            last.end = e.cp;
        } else {
            runs.push({ start: e.cp, end: e.cp, gid: e.gid });
        }
    }
    const segs = runs.map(r => ({ start: r.start, end: r.end, delta: (r.gid - r.start) & 0xffff, ro: 0 }));
    segs.push({ start: 0xffff, end: 0xffff, delta: 1, ro: 0 });
    const segCount = segs.length;
    const segX2 = segCount * 2;
    const length = 16 + segX2 * 4;
    const out = Buffer.alloc(length);
    out.writeUInt16BE(4, 0);
    out.writeUInt16BE(length, 2);
    out.writeUInt16BE(0, 4);
    out.writeUInt16BE(segX2, 6);
    let entrySelector = 0;
    while ((1 << (entrySelector + 1)) <= segCount) entrySelector++;
    const searchRange = (1 << entrySelector) * 2;
    out.writeUInt16BE(searchRange, 8);
    out.writeUInt16BE(entrySelector, 10);
    out.writeUInt16BE(segX2 - searchRange, 12);
    const endO = 14;
    const startO = endO + segX2 + 2;
    const deltaO = startO + segX2;
    const rangeO = deltaO + segX2;
    for (let i = 0; i < segCount; i++) {
        out.writeUInt16BE(segs[i].end, endO + i * 2);
        out.writeUInt16BE(segs[i].start, startO + i * 2);
        out.writeUInt16BE(segs[i].delta, deltaO + i * 2);
        out.writeUInt16BE(segs[i].ro, rangeO + i * 2);
    }
    return { table: out, segCount, length };
}

/* ------------------------------------------------------------------ *
 * 字形轮廓解析（与 tools/font-subset.js 同源）
 * ------------------------------------------------------------------ */

function parseSimplePoints(buf, glyfOff, absOff) {
    const numContours = buf.readInt16BE(absOff);
    let p = absOff + 10;
    const endPts = [];
    for (let i = 0; i < numContours; i++, p += 2) endPts.push(buf.readUInt16BE(p));
    const numPoints = numContours > 0 ? endPts[numContours - 1] + 1 : 0;
    const insLen = buf.readUInt16BE(p); p += 2 + insLen;
    const flags = [];
    while (flags.length < numPoints) {
        const f = buf[p++];
        flags.push(f);
        if (f & 0x08) { const r = buf[p++]; for (let k = 0; k < r; k++) flags.push(f); }
    }
    const xs = [];
    let x = 0;
    for (const f of flags) {
        if (f & 0x02) { const d = buf[p++]; x += (f & 0x10) ? d : -d; }
        else if (!(f & 0x10)) { x += buf.readInt16BE(p); p += 2; }
        xs.push(x);
    }
    const ys = [];
    let y = 0;
    for (const f of flags) {
        // y 的 same/positive 标志是 0x20（0x10 是 x 的）
        if (f & 0x04) { const d = buf[p++]; y += (f & 0x20) ? d : -d; }
        else if (!(f & 0x20)) { y += buf.readInt16BE(p); p += 2; }
        ys.push(y);
    }
    const contours = [];
    let s = 0;
    for (const e of endPts) { contours.push({ start: s, end: e }); s = e + 1; }
    return { contours, xs, ys, numContours, flags };
}

function analyzeComposite(buf, glyfOff, absOff, L) {
    let p = absOff + 10;
    const comps = [];
    for (;;) {
        const flags = buf.readUInt16BE(p);
        const glyphIndex = buf.readUInt16BE(p + 2);
        let q = p + 4;
        let dx = 0, dy = 0;
        if (flags & 0x0001) {
            if (flags & 0x0002) { dx = buf.readInt16BE(q); dy = buf.readInt16BE(q + 2); }
            q += 4;
        } else {
            if (flags & 0x0002) { dx = buf.readInt8(q); dy = buf.readInt8(q + 1); }
            q += 2;
        }
        let a = 1, b = 0, c = 0, d = 1;
        if (flags & 0x0008) { a = d = buf.readInt16BE(q) / 16384; q += 2; }
        else if (flags & 0x0040) { a = buf.readInt16BE(q) / 16384; d = buf.readInt16BE(q + 2) / 16384; q += 4; }
        else if (flags & 0x0080) {
            a = buf.readInt16BE(q) / 16384; b = buf.readInt16BE(q + 2) / 16384;
            c = buf.readInt16BE(q + 4) / 16384; d = buf.readInt16BE(q + 6) / 16384; q += 8;
        }
        comps.push({ flags, glyphIndex, dx, dy, a, b, c, d });
        if (!(flags & 0x0020)) break;
        p = q;
    }
    const contours = [];
    const xs = [];
    const ys = [];
    for (const comp of comps) {
        const path = collectRawPoints(buf, glyfOff, comp.glyphIndex, L);
        for (const c of path.contours) {
            const base = xs.length;
            for (let i = c.start; i <= c.end; i++) {
                xs.push(comp.a * path.xs[i] + comp.c * path.ys[i] + comp.dx);
                ys.push(comp.b * path.xs[i] + comp.d * path.ys[i] + comp.dy);
            }
            contours.push({ start: base, end: xs.length - 1 });
        }
    }
    return { comps, contours, xs, ys };
}

function collectRawPoints(buf, glyfOff, gid, L) {
    const start = L.offsets[gid];
    const end = L.offsets[gid + 1];
    if (start === end) return { contours: [], xs: [], ys: [], on: [], empty: true };
    const absOff = glyfOff + start;
    if (buf.readInt16BE(absOff) >= 0) {
        const s = parseSimplePoints(buf, glyfOff, absOff);
        const on = s.flags.map(f => !!(f & 0x01));
        return { contours: s.contours, xs: s.xs, ys: s.ys, on, empty: s.contours.length === 0 };
    }
    const c = analyzeComposite(buf, glyfOff, absOff, L);
    // 复合字形组件的曲线标志经变换合并后无法保留，全部视为 on-curve 会改变形状；
    // 本字体无复合字形，真遇到时直接拒绝，避免静默变形。
    if (c.contours.length) throw new Error(`字形 ${gid} 是复合字形，暂不支持作为供体`);
    return { contours: c.contours, xs: c.xs, ys: c.ys, on: [], empty: true };
}

function readLoca(buf) {
    const sfnt = readTables(buf);
    const loca = sfnt.tables.get('loca');
    const head = sfnt.tables.get('head');
    const maxp = sfnt.tables.get('maxp');
    if (!loca || !head || !maxp) throw new Error('缺少 loca/head/maxp 表');
    const numGlyphs = buf.readUInt16BE(maxp.offset + 4);
    const fmt = buf.readInt16BE(head.offset + 50);
    const offsets = [];
    for (let i = 0; i <= numGlyphs; i++) {
        offsets.push(fmt === 1 ? buf.readUInt32BE(loca.offset + i * 4) : buf.readUInt16BE(loca.offset + i * 2) * 2);
    }
    return { offsets, numGlyphs, fmt, glyfOff: sfnt.tables.get('glyf').offset, sfnt };
}

/* ------------------------------------------------------------------ *
 * 简单字形编码（flags 只用 on-curve 位，坐标一律 int16 增量，不做短向量压缩）
 * ------------------------------------------------------------------ */

function encodeSimpleGlyph(contours) {
    // contours: [{points: [{x, y, on}, ...]}, ...]，坐标已取整
    const numContours = contours.length;
    let numPoints = 0;
    let xMin = Infinity, yMin = Infinity, xMax = -Infinity, yMax = -Infinity;
    for (const c of contours) {
        numPoints += c.points.length;
        for (const p of c.points) {
            if (p.x < xMin) xMin = p.x;
            if (p.y < yMin) yMin = p.y;
            if (p.x > xMax) xMax = p.x;
            if (p.y > yMax) yMax = p.y;
        }
    }
    const body = Buffer.alloc(10 + numContours * 2 + 2 + numPoints * 5);
    let p = 0;
    body.writeInt16BE(numContours, p); p += 2;
    body.writeInt16BE(xMin, p); p += 2;
    body.writeInt16BE(yMin, p); p += 2;
    body.writeInt16BE(xMax, p); p += 2;
    body.writeInt16BE(yMax, p); p += 2;
    let n = 0;
    for (const c of contours) { n += c.points.length; body.writeUInt16BE(n - 1, p); p += 2; }
    body.writeUInt16BE(0, p); p += 2;                        // instructionLength = 0
    for (const c of contours) for (const pt of c.points) { body.writeUInt8(pt.on ? 0x01 : 0x00, p); p += 1; }
    let px = 0;
    for (const c of contours) for (const pt of c.points) { body.writeInt16BE(pt.x - px, p); p += 2; px = pt.x; }
    let py = 0;
    for (const c of contours) for (const pt of c.points) { body.writeInt16BE(pt.y - py, p); p += 2; py = pt.y; }
    return { body: body.subarray(0, p), numPoints, numContours, bbox: { xMin, yMin, xMax, yMax } };
}

/* ------------------------------------------------------------------ *
 * 拼字
 * ------------------------------------------------------------------ */

function contourBboxes(path) {
    return path.contours.map(c => {
        let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
        for (let i = c.start; i <= c.end; i++) {
            const x = path.xs[i], y = path.ys[i];
            if (x < x0) x0 = x;
            if (y < y0) y0 = y;
            if (x > x1) x1 = x;
            if (y > y1) y1 = y;
        }
        return { x0, y0, x1, y1, cx: (x0 + x1) / 2, cy: (y0 + y1) / 2, contour: c };
    });
}

function glyphBBox(path) {
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (const x of path.xs) { if (x < x0) x0 = x; if (x > x1) x1 = x; }
    for (const y of path.ys) { if (y < y0) y0 = y; if (y > y1) y1 = y; }
    return { x0, y0, x1, y1 };
}

/* ------------------------------------------------------------------ *
 * 轮廓压平与区域裁剪
 *
 * 本字体是自动描摹产物：多数偏旁与主体合并成一个大连通轮廓
 * （如「他」全字只有 1 条轮廓），按轮廓筛选取不出部件。
 * 因此 pick 的语义是「区域裁剪」：把轮廓的二次曲线压平为多边形，
 * 用 Sutherland–Hodgman 按矩形裁剪——笔画不跨界的偏旁完整保留，
 * 跨界的笔画沿裁剪线切齐。
 * ------------------------------------------------------------------ */

/** 把一条轮廓压平为折线多边形（隐式点展开 + 二次曲线细分） */
function flattenContour(path, c, segments) {
    const n = c.end - c.start + 1;
    if (n < 3) return [];
    const raw = [];
    for (let i = c.start; i <= c.end; i++) raw.push({ x: path.xs[i], y: path.ys[i], on: path.on[i] });
    // 相邻 off-curve 点之间补隐式 on-curve 中点
    const seq = [];
    for (let i = 0; i < n; i++) {
        const cur = raw[i], nxt = raw[(i + 1) % n];
        seq.push(cur);
        if (!cur.on && !nxt.on) seq.push({ x: (cur.x + nxt.x) / 2, y: (cur.y + nxt.y) / 2, on: true });
    }
    // 旋转序列，使起点为 on-curve
    while (seq.length && !seq[0].on) seq.push(seq.shift());
    if (!seq.length) return [];
    const poly = [];
    const m = seq.length;
    let i = 0;
    while (i < m) {
        const a = seq[i];
        const b = seq[(i + 1) % m];
        if (i === 0) poly.push({ x: a.x, y: a.y });
        if (b.on) {                                  // 直线段 a -> b
            poly.push({ x: b.x, y: b.y });
            i += 1;
        } else {                                     // 二次曲线 a -> b(控制) -> c
            const cc = seq[(i + 2) % m];
            for (let k = 1; k <= segments; k++) {
                const t = k / segments;
                const u = 1 - t;
                poly.push({
                    x: u * u * a.x + 2 * u * t * b.x + t * t * cc.x,
                    y: u * u * a.y + 2 * u * t * b.y + t * t * cc.y
                });
            }
            i += 2;
        }
    }
    if (poly.length >= 2) {
        const last = poly[poly.length - 1], first = poly[0];
        if (Math.abs(last.x - first.x) < 1e-6 && Math.abs(last.y - first.y) < 1e-6) poly.pop();
    }
    return poly;
}

/** 用一条边裁剪多边形（inside 判定由调用方给出） */
function clipEdge(poly, inside, intersect) {
    const out = [];
    for (let i = 0; i < poly.length; i++) {
        const cur = poly[i], prev = poly[(i + poly.length - 1) % poly.length];
        const curIn = inside(cur), prevIn = inside(prev);
        if (curIn) {
            if (!prevIn) out.push(intersect(prev, cur));
            out.push(cur);
        } else if (prevIn) {
            out.push(intersect(prev, cur));
        }
    }
    return out;
}

/** 矩形裁剪（Sutherland–Hodgman，逐边推进） */
function clipPolygon(poly, r) {
    const lerpX = (a, b, x) => ({ x, y: a.y + (b.y - a.y) * (x - a.x) / ((b.x - a.x) || 1e-9) });
    const lerpY = (a, b, y) => ({ x: a.x + (b.x - a.x) * (y - a.y) / ((b.y - a.y) || 1e-9), y });
    let p = poly;
    if (p.length) p = clipEdge(p, q => q.x >= r.x0, (a, b) => lerpX(a, b, r.x0));
    if (p.length) p = clipEdge(p, q => q.x <= r.x1, (a, b) => lerpX(a, b, r.x1));
    if (p.length) p = clipEdge(p, q => q.y >= r.y0, (a, b) => lerpY(a, b, r.y0));
    if (p.length) p = clipEdge(p, q => q.y <= r.y1, (a, b) => lerpY(a, b, r.y1));
    return p;
}

/**
 * 凸多边形裁剪（Sutherland–Hodgman 推广到任意凸边数）。
 * 顶点顺序不限（内部按有向面积统一成逆时针）。字的结构有穿插，
 * 直线矩形会切断跨界笔画时，用斜边/梯形边界沿笔缝走刀。
 */
function clipConvex(poly, verts) {
    // 统一为逆时针，使 inside = 点在每条边左侧
    let area = 0;
    for (let i = 0; i < verts.length; i++) {
        const a = verts[i], b = verts[(i + 1) % verts.length];
        area += a[0] * b[1] - b[0] * a[1];
    }
    const vs = area < 0 ? verts.slice().reverse() : verts;
    let p = poly;
    for (let i = 0; i < vs.length && p.length; i++) {
        const a = vs[i], b = vs[(i + 1) % vs.length];
        const dx = b[0] - a[0], dy = b[1] - a[1];
        const side = (q) => dx * (q.y - a[1]) - dy * (q.x - a[0]);   // >0 在左侧
        const intersect = (p1, p2) => {
            const s1 = side(p1), s2 = side(p2);
            const t = s1 / (s1 - s2 || 1e-9);
            return { x: p1.x + (p2.x - p1.x) * t, y: p1.y + (p2.y - p1.y) * t };
        };
        p = clipEdge(p, q => side(q) >= 0, intersect);
    }
    return p;
}

function polygonBBox(poly) {
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (const q of poly) {
        if (q.x < x0) x0 = q.x;
        if (q.y < y0) y0 = q.y;
        if (q.x > x1) x1 = q.x;
        if (q.y > y1) y1 = q.y;
    }
    return { x0, y0, x1, y1 };
}

/**
 * 点是否在折线多边形内（射线法，even-odd）。
 * 仅用于 cleanup：判断裁切后的轮廓是不是主轮廓内部的孔/细节。
 */
function pointInPolygon(x, y, poly) {
    let inside = false;
    for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
        const a = poly[i], b = poly[j];
        if (((a.y > y) !== (b.y > y)) &&
            (x < (b.x - a.x) * (y - a.y) / ((b.y - a.y) || 1e-9) + a.x)) {
            inside = !inside;
        }
    }
    return inside;
}

/**
 * 裁切清理：只保留主轮廓及其内部的孔/细节，丢掉被裁切线带出来的碎屑。
 * 为什么需要：沿曲线切「挪」时，扌的上下钩可能被切下一小段，它们与「那」不相连，
 * 但会一起被 dst 缩放，落到新字边缘变成孤立墨点。主轮廓内部的孔（如阝的圈）
 * 必须保留，所以不能简单地「只留最大轮廓」。
 */
function cleanupCutContours(contours) {
    if (contours.length < 2) return contours;
    const info = contours.map(c => {
        const bb = polygonBBox(c.points);
        return { c, bb, area: (bb.x1 - bb.x0) * (bb.y1 - bb.y0), cx: (bb.x0 + bb.x1) / 2, cy: (bb.y0 + bb.y1) / 2 };
    });
    let main = 0;
    for (let i = 1; i < info.length; i++) {
        if (info[i].area > info[main].area) main = i;
    }
    return info.filter((it, i) => {
        if (i === main) return true;
        // 被任一更大的轮廓包住 => 孔/内部细节，保留；否则是断口碎屑，丢弃
        return info.some((other, j) => j !== i && other.area > it.area
            && pointInPolygon(it.cx, it.cy, other.c.points));
    }).map(it => it.c);
}

/**
 * 把 [[x,y],...] 的曲线（bbox 分数，y 0 = 底）拆成若干凸梯形区域，供逐段裁剪。
 * 相邻梯形在同一个 (x,y) 点衔接，切出来的片段边缘重合，不会留下缝。
 * 曲线本身可以是凹的（S 形），这是单块 convex poly 做不到的。
 */
function curveToRegions(curve, bb, w, h, side) {
    const pts = curve.map(([x, y]) => ({ x, y })).sort((a, b) => a.y - b.y);
    const regions = [];
    for (let i = 0; i + 1 < pts.length; i++) {
        const a = pts[i], b = pts[i + 1];
        const ax = bb.x0 + a.x * w, ay = bb.y0 + a.y * h;
        const bx = bb.x0 + b.x * w, by = bb.y0 + b.y * h;
        regions.push(side === 'left'
            ? { poly: [[bb.x0, ay], [ax, ay], [bx, by], [bb.x0, by]] }
            : { poly: [[ax, ay], [bb.x1, ay], [bb.x1, by], [bx, by]] });
    }
    return { regions, pts };
}

/** 曲线在 y（bbox 分数）处的 x 值 */
function curveXAt(pts, y) {
    if (y <= pts[0].y) return pts[0].x;
    for (let i = 0; i + 1 < pts.length; i++) {
        const a = pts[i], b = pts[i + 1];
        if (y <= b.y) {
            const t = (y - a.y) / ((b.y - a.y) || 1e-9);
            return a.x + (b.x - a.x) * t;
        }
    }
    return pts[pts.length - 1].x;
}

/**
 * 只保留曲线右侧的片段：按每个片段的中心判断在曲线哪一侧。
 * 为什么不能只用 cleanup：曲线切出来的主轮廓本身就是多段（每段在曲线两侧各有一个
 * 中心），全局「最大轮廓」会把相邻段误删。按中心 x 与曲线比较，才能既丢掉扌的
 * 碎钩、又保留那的每一段。
 */
function keepSideOfCurve(contours, pts, bb, w, h, side) {
    return contours.filter(c => {
        const b = polygonBBox(c.points);
        const xf = ((b.x0 + b.x1) / 2 - bb.x0) / w;
        const yf = ((b.y0 + b.y1) / 2 - bb.y0) / h;
        const cut = curveXAt(pts, yf);
        return side === 'left' ? xf <= cut + 0.015 : xf >= cut - 0.015;
    });
}

/**
 * 从供体字形里按 pick 取件，返回 {contours:[{points:...}], bbox}（未变换）。
 * pick 缺省或只给 contours 时保留原始二次曲线（保真）；给区域时压平后裁剪
 * （输出全 on-curve 折线）。区域形式：
 *   x/y   分数矩形，等价于一个凸四边形；
 *   poly  凸多边形 [[fx,fy],...]，顶点顺序不限——沿笔缝走斜刀/曲线用；
 *   union [区域, ...] 多个区域的并集——L 形/阶梯形边界拆成凸块拼接；
 *   curve [[fx,fy],...] 高分辨率折线，默认只保留折线右侧——沿笔缝描曲线用；
 *         内部拆成逐段凸梯形，曲线可以是凹的（S 形），比单块 poly 更贴合笔缝。
 *   side  'left' 时保留曲线左侧（cut 左耳刀等左侧偏旁用），默认 'right'。
 *   cleanup true 时丢弃区域裁切带出的、不在主轮廓内部的碎屑（见 cleanupCutContours）；
 *           curve 模式按曲线侧别清理（见 keepSideOfCurve），不再重复 cleanup。
 * contours = [i...] 可叠加：先按轮廓序号筛，再裁剪。
 */
function extractPart(path, pick) {
    const bb = glyphBBox(path);
    const w = bb.x1 - bb.x0 || 1;
    const h = bb.y1 - bb.y0 || 1;
    const idxFilter = (pick && pick.contours) ? new Set(pick.contours) : null;

    // 规范化出区域列表（bbox 分数 -> 字体单位）；无区域 = 不裁剪
    let regions = null;
    let curvePts = null;
    if (pick && pick.curve && pick.curve.length >= 2) {
        const side = pick.side === 'left' ? 'left' : 'right';
        const cr = curveToRegions(pick.curve, bb, w, h, side);
        regions = cr.regions;
        curvePts = cr.pts;
    } else if (pick && (pick.x || pick.y || pick.poly || pick.union)) {
        const toRect = (p) => ({
            x0: p.x ? bb.x0 + p.x[0] * w : bb.x0,
            x1: p.x ? bb.x0 + p.x[1] * w : bb.x1,
            y0: p.y ? bb.y0 + p.y[0] * h : bb.y0,
            y1: p.y ? bb.y0 + p.y[1] * h : bb.y1
        });
        const toPoly = (p) => p.poly.map(([fx, fy]) => [bb.x0 + fx * w, bb.y0 + fy * h]);
        const norm = (p) => p.poly ? { poly: toPoly(p) } : { rect: toRect(p) };
        regions = pick.union ? pick.union.map(norm) : [norm(pick)];
    }

    if (!regions) {
        // 整字形（或按轮廓序号）原样取用，保留曲线
        const contours = [];
        path.contours.forEach((c, i) => {
            if (idxFilter && !idxFilter.has(i)) return;
            const pts = [];
            for (let k = c.start; k <= c.end; k++) pts.push({ x: path.xs[k], y: path.ys[k], on: path.on[k] });
            if (pts.length >= 3) contours.push({ points: pts });
        });
        let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
        for (const c of contours) for (const p of c.points) {
            if (p.x < x0) x0 = p.x;
            if (p.y < y0) y0 = p.y;
            if (p.x > x1) x1 = p.x;
            if (p.y > y1) y1 = p.y;
        }
        return { contours, bbox: { x0, y0, x1, y1 } };
    }

    const contours = [];
    const pushClipped = (polys) => {
        for (const clipped of polys) {
            if (clipped.length < 3) continue;
            const cb = polygonBBox(clipped);
            // 丢弃自动描摹的噪点碎屑（宽高都极小）
            if (cb.x1 - cb.x0 < 2 && cb.y1 - cb.y0 < 2) continue;
            contours.push({ points: clipped.map(q => ({ x: q.x, y: q.y, on: true })) });
        }
    };
    path.contours.forEach((c, i) => {
        if (idxFilter && !idxFilter.has(i)) return;
        const poly = flattenContour(path, c, 12);
        for (const r of regions) {
            pushClipped([r.poly ? clipConvex(poly, r.poly) : clipPolygon(poly, r.rect)]);
        }
    });
    let kept = contours;
    if (curvePts) kept = keepSideOfCurve(kept, curvePts, bb, w, h, pick.side === 'left' ? 'left' : 'right');
    else if (pick && pick.cleanup) kept = cleanupCutContours(kept);
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (const c of kept) for (const p of c.points) {
        if (p.x < x0) x0 = p.x;
        if (p.y < y0) y0 = p.y;
        if (p.x > x1) x1 = p.x;
        if (p.y > y1) y1 = p.y;
    }
    return { contours: kept, bbox: { x0, y0, x1, y1 } };
}

/** 把部件仿射映射到排版框内的目标矩形（dst 为框分数 [x0,y0,x1,y1]，y 0 = 框底） */
function placePart(part, dst, frame, opts) {
    const fx = frame.x1 - frame.x0;
    const fy = frame.y1 - frame.y0;
    const tx0 = frame.x0 + dst[0] * fx;
    const ty0 = frame.y0 + dst[1] * fy;
    const tx1 = frame.x0 + dst[2] * fx;
    const ty1 = frame.y0 + dst[3] * fy;
    const sw = part.bbox.x1 - part.bbox.x0 || 1;
    const sh = part.bbox.y1 - part.bbox.y0 || 1;
    const sx = (tx1 - tx0) / sw;
    const sy = (ty1 - ty0) / sh;
    // shearY：竖向错切，y += k*(x-中心)，用来把倾斜的横画压平（竖画仍保持竖直）。
    const k = (opts && opts.shearY) || 0;
    const cx = (tx0 + tx1) / 2;
    return part.contours.map(c => ({
        points: c.points.map(p => {
            const x = Math.round(tx0 + (p.x - part.bbox.x0) * sx);
            const y = Math.round(ty0 + (p.y - part.bbox.y0) * sy + k * (x - cx));
            return { x, y, on: p.on };
        })
    }));
}

/**
 * 主流程：按 spec 造字并追加进字体。
 * 返回 { buffer, report }。
 */
function compose(src, spec) {
    const report = { notes: [], dropped: [], made: [], skipped: [] };
    const L = readLoca(src);
    const { sfnt } = L;
    const tables = sfnt.tables;
    for (const tag of ['cmap', 'glyf', 'loca', 'head', 'hhea', 'hmtx', 'maxp', 'name', 'OS/2', 'post']) {
        if (!tables.has(tag)) throw new Error(`源字体缺少必需的表：${tag}`);
    }

    const cmapInfo = readCmapMap(src, tables.get('cmap'));
    const cmap = cmapInfo.map;

    const hmtxOld = tables.get('hmtx').data;
    const hheaOld = tables.get('hhea').data;
    const numHMetrics = hheaOld.readUInt16BE(34);
    const advanceOf = (g) => {
        if (g < numHMetrics) return hmtxOld.readUInt16BE(g * 4);
        if (numHMetrics > 0) return hmtxOld.readUInt16BE((numHMetrics - 1) * 4);
        return 0;
    };

    const gidOfChar = (ch) => cmap.get(ch.codePointAt(0)) || 0;
    const pathOfGid = (gid) => collectRawPoints(src, L.glyfOff, gid, L);

    /* 排版框：参照字包围盒 */
    const refGid = gidOfChar(spec.reference);
    if (!refGid) throw new Error(`参照字「${spec.reference}」不在源字体里`);
    const refPath = pathOfGid(refGid);
    const frame = glyphBBox(refPath);
    const refAdvance = advanceOf(refGid);
    report.notes.push(`排版框取自「${spec.reference}」：bbox [${frame.x0},${frame.y0},${frame.x1},${frame.y1}]，advance ${refAdvance}`);

    /* 造字：已造字形可作为后续字的供体 */
    const madePaths = new Map();      // char -> path 结构（与 collectRawPoints 同形）
    const newGlyphs = [];             // { char, cp, body, advance, lsb, numPoints, numContours, bbox }
    const donorPath = (ch) => {
        if (madePaths.has(ch)) return madePaths.get(ch);
        const gid = gidOfChar(ch);
        if (!gid) return null;
        return pathOfGid(gid);
    };

    for (const entry of spec.chars) {
        const ch = entry.char;
        const cp = ch.codePointAt(0);
        if (cmap.has(cp)) { report.skipped.push({ char: ch, reason: '源字体已收录' }); continue; }
        if (cp > 0xffff) { report.skipped.push({ char: ch, reason: '超出 BMP（format 4 无法表达）' }); continue; }
        const contours = [];
        let ok = true;
        for (const part of entry.parts) {
            const dp = donorPath(part.donor);
            if (!dp) {
                report.skipped.push({ char: ch, reason: `供体「${part.donor}」不存在` });
                ok = false;
                break;
            }
            const extracted = extractPart(dp, part.pick);
            if (!extracted.contours.length) {
                report.skipped.push({ char: ch, reason: `供体「${part.donor}」按 pick ${JSON.stringify(part.pick || {})} 取不到轮廓` });
                ok = false;
                break;
            }
            contours.push(...placePart(extracted, part.dst, frame, part));
        }
        if (!ok) continue;
        const enc = encodeSimpleGlyph(contours);
        newGlyphs.push({
            char: ch, cp, body: enc.body,
            advance: refAdvance, lsb: enc.bbox.xMin,
            numPoints: enc.numPoints, numContours: enc.numContours, bbox: enc.bbox
        });
        // 登记为后续字的供体：组装与 collectRawPoints 同形的结构
        const xs = [], ys = [], on = [], cs = [];
        for (const c of contours) {
            const start = xs.length;
            for (const p of c.points) { xs.push(p.x); ys.push(p.y); on.push(p.on); }
            cs.push({ start, end: xs.length - 1 });
        }
        madePaths.set(ch, { contours: cs, xs, ys, on, empty: false });
        report.made.push({ char: ch, cp, contours: enc.numContours, points: enc.numPoints, bbox: enc.bbox });
    }
    if (!newGlyphs.length) throw new Error('没有造出任何新字，检查 spec 与供体覆盖');

    /* --- 重建 glyf / loca（既有字形原样，新字形追加；loca 统一 long 格式） --- */
    const glyfOld = tables.get('glyf').data;
    const bodies = [Buffer.from(glyfOld)];                 // 旧 glyf 整体保留（其内部对齐已合规）
    const newOffsets = [];
    let cursor = glyfOld.length + ((4 - (glyfOld.length % 4)) % 4);
    for (const g of newGlyphs) {
        newOffsets.push(cursor);
        bodies.push(g.body);
        cursor += g.body.length + ((4 - (g.body.length % 4)) % 4);
    }
    const glyfNew = Buffer.alloc(cursor);
    {
        let p = 0;
        for (const b of bodies) { b.copy(glyfNew, p); p += b.length + ((4 - (b.length % 4)) % 4); }
    }
    const totalGlyphs = L.numGlyphs + newGlyphs.length;
    const locaNew = Buffer.alloc((totalGlyphs + 1) * 4);
    for (let i = 0; i <= L.numGlyphs; i++) locaNew.writeUInt32BE(L.offsets[i], i * 4);
    newOffsets.forEach((o, i) => locaNew.writeUInt32BE(o, (L.numGlyphs + i) * 4));
    locaNew.writeUInt32BE(cursor, totalGlyphs * 4);

    /* --- maxp：numGlyphs + maxPoints/maxContours（全字形扫一遍取真值） --- */
    const maxpNew = Buffer.from(tables.get('maxp').data);
    maxpNew.writeUInt16BE(totalGlyphs, 4);
    let maxPoints = 0, maxContours = 0;
    for (let g = 0; g < L.numGlyphs; g++) {
        const s = L.offsets[g], e = L.offsets[g + 1];
        if (e <= s) continue;
        const n = src.readInt16BE(L.glyfOff + s);
        if (n < 0) continue;                               // 本字体无复合字形；有则跳过（其组件已被各自统计）
        if (n > maxContours) maxContours = n;
        const np = src.readUInt16BE(L.glyfOff + s + 10 + (n - 1) * 2) + 1;
        if (np > maxPoints) maxPoints = np;
    }
    for (const g of newGlyphs) {
        if (g.numContours > maxContours) maxContours = g.numContours;
        if (g.numPoints > maxPoints) maxPoints = g.numPoints;
    }
    if (maxpNew.length >= 10) {
        maxpNew.writeUInt16BE(maxPoints, 6);
        maxpNew.writeUInt16BE(maxContours, 8);
    }

    /* --- hmtx / hhea：新字形追加完整度量 --- */
    const hmtxNew = Buffer.alloc(numHMetrics * 4 + newGlyphs.length * 4 + (L.numGlyphs - numHMetrics) * 2);
    hmtxOld.copy(hmtxNew, 0, 0, numHMetrics * 4);
    newGlyphs.forEach((g, i) => {
        hmtxNew.writeUInt16BE(g.advance, numHMetrics * 4 + i * 4);
        hmtxNew.writeInt16BE(g.lsb, numHMetrics * 4 + i * 4 + 2);
    });
    hmtxOld.copy(hmtxNew, numHMetrics * 4 + newGlyphs.length * 4, numHMetrics * 4);
    const hheaNew = Buffer.from(hheaOld);
    hheaNew.writeUInt16BE(numHMetrics + newGlyphs.length, 34);
    const advMax = Math.max(hheaOld.readUInt16BE(10), ...newGlyphs.map(g => g.advance));
    hheaNew.writeUInt16BE(advMax, 10);

    /* --- cmap：既有映射 + 新码点 --- */
    const cmapEntries = [...cmap.entries()].map(([cp, gid]) => ({ cp, gid }));
    newGlyphs.forEach((g, i) => cmapEntries.push({ cp: g.cp, gid: L.numGlyphs + i }));
    cmapEntries.sort((a, b) => a.cp - b.cp);
    const cmap4 = buildCmapFormat4(cmapEntries);
    const cmapNew = Buffer.alloc(12 + cmap4.table.length);
    cmapNew.writeUInt16BE(0, 0);
    cmapNew.writeUInt16BE(1, 2);
    cmapNew.writeUInt16BE(3, 4);
    cmapNew.writeUInt16BE(1, 6);
    cmapNew.writeUInt32BE(12, 8);
    cmap4.table.copy(cmapNew, 12);

    /* --- head：loca 保持 long；包围盒并入新字形 --- */
    const headNew = Buffer.from(tables.get('head').data);
    if (L.fmt !== 1) {
        report.notes.push(`源字体 loca 为 short 格式，输出已转为 long`);
    }
    headNew.writeInt16BE(1, 50);
    headNew.writeUInt32BE(0, 8);
    let hx0 = headNew.readInt16BE(36), hy0 = headNew.readInt16BE(38);
    let hx1 = headNew.readInt16BE(40), hy1 = headNew.readInt16BE(42);
    for (const g of newGlyphs) {
        if (g.bbox.xMin < hx0) hx0 = g.bbox.xMin;
        if (g.bbox.yMin < hy0) hy0 = g.bbox.yMin;
        if (g.bbox.xMax > hx1) hx1 = g.bbox.xMax;
        if (g.bbox.yMax > hy1) hy1 = g.bbox.yMax;
    }
    headNew.writeInt16BE(hx0, 36); headNew.writeInt16BE(hy0, 38);
    headNew.writeInt16BE(hx1, 40); headNew.writeInt16BE(hy1, 42);

    /* --- 组装：vhea/vmtx 丢弃，其余原样保留 --- */
    const replaced = new Map([
        ['glyf', glyfNew], ['loca', locaNew], ['maxp', maxpNew], ['hmtx', hmtxNew],
        ['hhea', hheaNew], ['cmap', cmapNew], ['head', headNew]
    ]);
    const keptTables = [];
    for (const tag of sfnt.order) {
        if (replaced.has(tag)) { keptTables.push({ tag, data: replaced.get(tag) }); continue; }
        if (tag === 'vmtx' || tag === 'vhea') {
            report.dropped.push({ tag, reason: '新字形没有垂直度量，保留会让 vmtx 条目数与字形数不符（横排用不到竖排表）' });
            continue;
        }
        keptTables.push({ tag, data: Buffer.from(tables.get(tag).data) });
    }

    report.source = { size: src.length, numGlyphs: L.numGlyphs, numHMetrics };
    report.output = { numGlyphs: totalGlyphs, cmapSegments: cmap4.segCount };
    report.expectNew = newGlyphs.map((g, i) => ({ cp: g.cp, gid: L.numGlyphs + i, char: g.char }));
    report.spotCheck = [...cmap.entries()].filter((_, i) => i % 997 === 0).map(([cp, gid]) => ({ cp, gid }));

    const out = buildSfnt(sfnt.version, keptTables);
    return { buffer: out, report };
}

/* ------------------------------------------------------------------ *
 * 自检
 * ------------------------------------------------------------------ */

function verifyFont(buf, expect) {
    const problems = [];
    if (buf.length < 12) return ['文件过小'];
    const numTables = buf.readUInt16BE(4);
    const dir = dirFields(numTables);
    if (buf.readUInt16BE(6) !== dir.searchRange) problems.push('searchRange 不正确');
    if (buf.readUInt16BE(8) !== dir.entrySelector) problems.push('entrySelector 不正确');
    if (buf.readUInt16BE(10) !== dir.rangeShift) problems.push('rangeShift 不正确');

    const entries = [];
    const spans = [];
    for (let i = 0; i < numTables; i++) {
        const o = 12 + i * 16;
        const tag = buf.toString('latin1', o, o + 4);
        const checksum = buf.readUInt32BE(o + 4);
        const offset = buf.readUInt32BE(o + 8);
        const length = buf.readUInt32BE(o + 12);
        if (offset + length > buf.length) problems.push(`表 ${tag} 越界`);
        if (offset % 4 !== 0) problems.push(`表 ${tag} 未 4 字节对齐`);
        const s = checksumOf(buf, offset, length, tag === 'head');
        if (s !== checksum) problems.push(`表 ${tag} 校验和不符`);
        entries.push({ tag, offset, length });
        spans.push([offset, offset + length, tag]);
    }
    spans.sort((a, b) => a[0] - b[0]);
    for (let i = 1; i < spans.length; i++) {
        if (spans[i][0] < spans[i - 1][1]) problems.push(`表 ${spans[i][2]} 与 ${spans[i - 1][2]} 数据区重叠`);
    }

    const byTag = new Map(entries.map(e => [e.tag, e]));
    const head = byTag.get('head');
    const maxp = byTag.get('maxp');
    const loca = byTag.get('loca');
    const glyf = byTag.get('glyf');
    if (!head || !maxp || !loca || !glyf) return problems.concat(['缺少 head/maxp/loca/glyf']);

    const numGlyphs = buf.readUInt16BE(maxp.offset + 4);
    if (buf.readInt16BE(head.offset + 50) !== 1) problems.push('indexToLocFormat 应为 1（long）');
    if (loca.length !== (numGlyphs + 1) * 4) problems.push(`loca 长度与 numGlyphs ${numGlyphs} 不匹配`);
    const locaOffsets = [];
    for (let i = 0; i <= numGlyphs; i++) locaOffsets.push(buf.readUInt32BE(loca.offset + i * 4));
    for (let i = 0; i < numGlyphs; i++) {
        if (locaOffsets[i] > locaOffsets[i + 1]) problems.push(`loca 非单调：glyph ${i}`);
    }
    if (locaOffsets[numGlyphs] !== glyf.length) problems.push('loca 末项与 glyf 长度不一致');

    const sum = checksumOf(buf, 0, buf.length, false);
    if (sum !== SFNT_CHECKSUM_MAGIC) problems.push(`整文件校验和 ${sum.toString(16)} 应为 ${SFNT_CHECKSUM_MAGIC.toString(16)}`);

    const cmapT = byTag.get('cmap');
    if (cmapT) {
        const sub = cmapT.offset + 12;                     // 单个子表，偏移固定 12
        for (const { cp, gid, char } of expect.expectNew) {
            const g = lookupFormat4(buf, sub, cp);
            if (g !== gid) { problems.push(`新字「${char}」U+${cp.toString(16)} 解析为 ${g}，期望 ${gid}`); continue; }
            if (locaOffsets[g + 1] <= locaOffsets[g]) problems.push(`新字「${char}」轮廓为空`);
        }
        for (const { cp, gid } of expect.spotCheck) {
            const g = lookupFormat4(buf, sub, cp);
            if (g !== gid) problems.push(`既有码点 U+${cp.toString(16)} 解析为 ${g}，期望 ${gid}（既有映射被破坏）`);
        }
    }
    return problems;
}

/* ------------------------------------------------------------------ *
 * 主流程
 * ------------------------------------------------------------------ */

function usage() {
    console.error('用法：node tools/font-compose.js [--in <输入.ttf>] [--out <输出.ttf>] [--spec <spec.js>] [--dump 字串] [--no-verify]');
}

function main() {
    const argv = process.argv.slice(2);
    const opt = { in: null, out: null, spec: null, dump: null, verify: true };
    for (let i = 0; i < argv.length; i++) {
        if (argv[i] === '--in') opt.in = argv[++i];
        else if (argv[i] === '--out') opt.out = argv[++i];
        else if (argv[i] === '--spec') opt.spec = argv[++i];
        else if (argv[i] === '--dump') opt.dump = argv[++i];
        else if (argv[i] === '--no-verify') opt.verify = false;
        else { usage(); process.exit(1); }
    }
    const root = path.resolve(__dirname, '..');
    const inPath = opt.in || path.join(root, 'assets/fonts/郭沫若书法字体-fixed.ttf');
    const outPath = opt.out || path.join(root, 'assets/fonts/郭沫若书法字体-comp.ttf');
    const specPath = opt.spec || path.join(__dirname, 'font-compose.spec.js');
    if (!fs.existsSync(inPath)) {
        console.error(`输入字体不存在：${inPath}\n先跑 npm run font:repair 生成 -fixed.ttf。`);
        process.exit(1);
    }
    const spec = require(specPath);
    const src = fs.readFileSync(inPath);

    /* --dump：打印字形轮廓信息，供调参 */
    if (opt.dump) {
        const L = readLoca(src);
        const cmapInfo = readCmapMap(src, tables_of(L.sfnt));
        for (const ch of opt.dump) {
            const gid = cmapInfo.map.get(ch.codePointAt(0)) || 0;
            if (!gid) { console.log(`${ch}  U+${ch.codePointAt(0).toString(16)}  未收录`); continue; }
            const p = collectRawPoints(src, L.glyfOff, gid, L);
            const bb = glyphBBox(p);
            const w = bb.x1 - bb.x0 || 1, h = bb.y1 - bb.y0 || 1;
            console.log(`${ch}  U+${ch.codePointAt(0).toString(16)}  gid=${gid}  bbox=[${bb.x0},${bb.y0},${bb.x1},${bb.y1}]  轮廓数=${p.contours.length}`);
            contourBboxes(p).forEach((c, i) => {
                console.log(`   #${i}  [${c.x0},${c.y0},${c.x1},${c.y1}]  中心分数=(${((c.cx - bb.x0) / w).toFixed(2)}, ${((c.cy - bb.y0) / h).toFixed(2)})  点数=${c.contour.end - c.contour.start + 1}`);
            });
        }
        return;
    }

    console.log(`输入：${inPath}（${(src.length / 1048576).toFixed(2)} MB）`);
    console.log(`规格：${specPath}（${spec.chars.length} 个目标字）`);
    const { buffer: out, report: rep } = compose(src, spec);

    console.log(`\n源字体：numGlyphs ${rep.source.numGlyphs}，numberOfHMetrics ${rep.source.numHMetrics}`);
    for (const n of rep.notes) console.log(`  注意：${n}`);
    console.log(`\n造出 ${rep.made.length} 字：`);
    for (const m of rep.made) {
        console.log(`  ${m.char}  U+${m.cp.toString(16).toUpperCase()}  轮廓 ${m.contours}  点 ${m.points}  bbox [${m.bbox.xMin},${m.bbox.yMin},${m.bbox.xMax},${m.bbox.yMax}]`);
    }
    if (rep.skipped.length) {
        console.log(`\n跳过 ${rep.skipped.length} 字：`);
        for (const s of rep.skipped) console.log(`  ${s.char}：${s.reason}`);
    }
    for (const d of rep.dropped) console.log(`丢弃的表：${d.tag} —— ${d.reason}`);

    if (opt.verify) {
        const problems = verifyFont(out, rep);
        console.log('\n自检：');
        if (problems.length) {
            for (const p of problems) console.log(`  ✗ ${p}`);
            console.error('自检未通过，未写出文件。');
            process.exit(1);
        }
        console.log('  ✓ 表目录 / 对齐 / 无越界重叠 / 逐表校验和 / 整文件 0xB1B0AFBA');
        console.log(`  ✓ loca 单调，末项 = glyf 长度；${rep.expectNew.length} 个新码点解析到非空轮廓`);
        console.log(`  ✓ 既有码点抽样 ${rep.spotCheck.length} 个，映射与源字体一致`);
    }

    fs.mkdirSync(path.dirname(path.resolve(outPath)), { recursive: true });
    fs.writeFileSync(outPath, out);
    const sha = crypto.createHash('sha256').update(out).digest('hex');
    console.log(`\n写出 ${outPath}`);
    console.log(`  大小 ${(src.length / 1048576).toFixed(2)} MB -> ${(out.length / 1048576).toFixed(2)} MB，字形 ${rep.source.numGlyphs} -> ${rep.output.numGlyphs}`);
    console.log(`  sha256 ${sha}`);
}

function tables_of(sfnt) { return sfnt.tables.get('cmap'); }

if (require.main === module) main();

module.exports = {
    readTables, readLoca, readCmapMap, collectRawPoints, flattenContour,
    glyphBBox, buildCmapFormat4, lookupFormat4, compose, verifyFont
};
