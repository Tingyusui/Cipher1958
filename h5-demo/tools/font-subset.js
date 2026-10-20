#!/usr/bin/env node
/**
 * 字体子集化工具（零依赖，纯 Node 内置模块）：把「郭沫若书法字体.ttf」裁剪成只含
 * H5 与 Godot 原型实际用字的副本——两端共用同一份子集，避免一端缺字。
 *
 *   node tools/font-subset.js <输入.ttf> <输出.ttf> [字符集文件或字符串]
 *   node tools/font-subset.js assets/fonts/郭沫若书法字体-fixed.ttf assets/fonts/郭沫若书法字体-subset.ttf
 *
 * 不传第 3 个参数时，自动扫描 demo 源码收集用字：
 *   index.html、css/**、js/**（排除 dist/、tools/、tests/、docs/），
 *   取全部非 ASCII 字符 + ASCII 可打印区间 0x20-0x7E。
 * 传入时：若参数是存在的文件路径则读取其 UTF-8 文本，否则把参数本身当作字符集字符串。
 *
 * 与 tools/font-repair.js 的分工：font-repair.js 只修元数据、逐字节保留字形数据；
 * 本工具会真正重排字形，因此必须重建所有引用字形编号的表。
 *
 * 处理流程：
 *   1. 解析 sfnt 表目录（每张表做越界检查）。
 *   2. 解析 cmap 的 Windows (3,1) format 4 子表，得到 码点 -> 旧字形号。
 *   3. 计算保留字形集合：glyph 0 (.notdef) + 目标码点映射到的字形；
 *      并递归展开复合字形（numberOfContours < 0）的组件字形。
 *   4. 以「旧字形号升序」为顺序重建 glyf + loca（loca 统一用 long 格式），
 *      同时生成 旧->新 字形号映射；复合字形的组件编号一并改写为新编号。
 *   5. 更新 maxp.numGlyphs；重建 hmtx + hhea.numberOfHMetrics
 *      （每个保留字形一条 long metric，numberOfHMetrics = 新字形总数）。
 *   6. 重建 cmap：单个 Windows (3,1) format 4 子表，目标码点 -> 新字形号，
 *      正确处理 idDelta / idRangeOffset，并以强制的 0xFFFF 段收尾。
 *   7. 重算 head.indexToLocFormat / head.checkSumAdjustment、每张表的目录校验和、
 *      表目录 searchRange/entrySelector/rangeShift。
 *
 * 被丢弃的表及原因（写入日志）：
 *   - GSUB：其 coverage/lookup 数据按旧字形编号建立，子集化后必然错位；本字体该表只是
 *           vert 竖排特性，H5 横排用不到。
 *   - vhea / vmtx：vmtx 与 hmtx 一样按字形编号索引，字段与字形一一对应，无法在不重排的
 *           情况下保留；本 H5 不使用竖排，故整对丢弃（只丢 vmtx 会让 vhea 说谎）。
 *   - 其余任何被硬编码为「按字形编号索引」的表（如 VORG、hdmx、LTSH、VDMX、kern 等）
 *           一律丢弃，原因逐张打印。
 *   - 不引用字形编号的表全部原样保留：OS/2、name、post、cvt、fpgm、prep、gasp 等。
 *
 * 写出前自检（verifySubset），任何一项不过都不写文件并以非零码退出：
 *   表目录派生字段、无表越界/重叠、逐表校验和（head 的按 checkSumAdjustment=0 计算）、
 *   整文件校验和 = 0xB1B0AFBA、loca 长度 = (numGlyphs+1)*4 且单调、
 *   每个目标码点都能经新 cmap 解析到非空轮廓的字形
 *   （原字体本身就没有的字符单列为「源字体缺失」，不算失败）。
 */
'use strict';

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { collectGodotChars } = require('./font-audit.js');

const SFNT_CHECKSUM_MAGIC = 0xb1b0afba;
const HEAD_MAGIC = 0x5f0f3cf5;

/** 必须丢弃的表：按字形编号索引，或依赖旧字形编号的空间 */
const GLYPH_INDEXED_TABLES = new Map([
    ['GSUB', 'coverage/lookup 按旧字形编号建立，子集化后错位（本字体仅 vert 竖排特性，H5 用不到）'],
    ['vmtx', '与 hmtx 同构、按字形编号一一对应，无法在不重排的情况下保留'],
    ['vhea', '与 vmtx 成对（vmtx 已丢弃，保留会让 vhea 指向不存在的度量）'],
    ['VORG', '按字形编号索引的垂直原点表'],
    ['hdmx', '按字形编号索引的设备度量表'],
    ['LTSH', '按字形编号索引的线性阈值表'],
    ['VDMX', '设备度量表（依赖字形集合）'],
    ['kern', '字距对按旧字形编号索引'],
    ['JSTF', '与 GSUB/GPOS 同理按旧字形编号索引']
]);

/* ------------------------------------------------------------------ *
 * sfnt 容器
 * ------------------------------------------------------------------ */

/** 解析表目录并做越界检查 */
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

/** sfnt 目录的派生字段 */
function dirFields(numTables) {
    let entrySelector = 0;
    while ((1 << (entrySelector + 1)) <= numTables) entrySelector++;
    const searchRange = (1 << entrySelector) * 16;
    return { entrySelector, searchRange, rangeShift: numTables * 16 - searchRange };
}

/** 累加 4 字节大端字的校验和；nocheckAdj=true 时跳过 head 的 checkSumAdjustment 字段 */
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

/**
 * 组装 sfnt：表按 tag 升序排布，逐表 4 字节对齐，
 * 逐表校验和（head 按 checkSumAdjustment=0 计），最后写 head.checkSumAdjustment
 * 使整文件校验和等于 0xB1B0AFBA。
 */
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
    // head 的目录校验和必须按 checkSumAdjustment=0 计算，避免循环依赖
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

/** 列出 cmap 子表，返回 [{platform, encoding, format, offset, length}] */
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
            else if (format === 6) length = buf.readUInt16BE(sub + 2);
            else if (format === 0) length = 262;
        } catch (e) { length = 0; }
        out.push({
            platform: buf.readUInt16BE(rec),
            encoding: buf.readUInt16BE(rec + 2),
            format, offset: sub, length,
            data: buf.subarray(sub, sub + length)
        });
    }
    return out;
}

/** 在 format 4 子表里查码点，返回旧字形号（0 表示无该字形） */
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

/** 从 Windows (3,1) format 4 子表构建 码点 -> 旧字形号（跳过映射为 0 的码点） */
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

/**
 * 生成 Windows (3,1) format 4 子表（含 14 字节头）。
 * 段策略：把「连续码点且新字形号也连续」的游程合成一段，一律用 idDelta 表达，
 * idRangeOffset 恒为 0（无需 glyphIdArray）；末尾追加强制的 0xFFFF 段。
 */
function buildCmapFormat4(entries) {
    // entries: [{cp, gid}]，按 cp 升序、gid 非 0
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
    segs.push({ start: 0xffff, end: 0xffff, delta: 1, ro: 0 });   // 强制终止段：0xFFFF + 1 = 0
    const segCount = segs.length;
    const segX2 = segCount * 2;
    const length = 16 + segX2 * 4;                                // 头14 + 4 个数组(+2 保留) + 终止段
    const out = Buffer.alloc(length);
    out.writeUInt16BE(4, 0);
    out.writeUInt16BE(length, 2);
    out.writeUInt16BE(0, 4);                                      // language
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
 * 字形轮廓
 * ------------------------------------------------------------------ */

/** 解析简单字形的点位（含 repeat 展开），返回按轮廓分组的点数组 */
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
        // y 的 same/positive 标志是 0x20（0x10 是 x 的）；此前误用 0x10，
        // 因果肉复制不经过点位解析而未暴露，复合字形包围盒复核会受影响
        if (f & 0x04) { const d = buf[p++]; y += (f & 0x20) ? d : -d; }
        else if (!(f & 0x20)) { y += buf.readInt16BE(p); p += 2; }
        ys.push(y);
    }
    const contours = [];
    let s = 0;
    for (const e of endPts) { contours.push({ start: s, end: e }); s = e + 1; }
    return { contours, xs, ys, numContours, flags };
}

/**
 * 解析复合字形的组件记录：返回组件（含在新 glyf 中的字段偏移，便于改写字形号）、
 * 本例实际轮廓点、以及声明包围盒。
 */
function analyzeComposite(buf, glyfOff, absOff, L) {
    const xMin = buf.readInt16BE(absOff + 2);
    const yMin = buf.readInt16BE(absOff + 4);
    const xMax = buf.readInt16BE(absOff + 6);
    const yMax = buf.readInt16BE(absOff + 8);
    let p = absOff + 10;
    const comps = [];
    for (;;) {
        const flags = buf.readUInt16BE(p);
        const gidFieldOff = p + 2;                 // 需要改写为新字形号的字段
        const glyphIndex = buf.readUInt16BE(p + 2);
        let q = p + 4;
        let dx = 0, dy = 0;
        if (flags & 0x0001) {                       // ARG_1_AND_2_ARE_WORDS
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
        comps.push({ flags, glyphIndex, gidFieldOff, dx, dy, a, b, c, d });
        if (!(flags & 0x0020)) break;               // MORE_COMPONENTS
        p = q;
    }
    // 组件点集 -> 变换 -> 合并
    const contours = [];
    const xs = [];
    const ys = [];
    for (const comp of comps) {
        const path = collectRawPoints(buf, glyfOff, comp.glyphIndex, L);
        for (const c of path.contours) {
            const base = xs.length;
            for (let i = c.start; i <= c.end; i++) {
                const px = path.xs[i], py = path.ys[i];
                xs.push(comp.a * px + comp.c * py + comp.dx);
                ys.push(comp.b * px + comp.d * py + comp.dy);
            }
            contours.push({ start: base, end: xs.length - 1 });
        }
    }
    return { comps, contours, xs, ys, declared: { xMin, yMin, xMax, yMax } };
}

/** 把一个字形（简单或复合）解析为原始点集（复合字形的点已做变换、未取整） */
function collectRawPoints(buf, glyfOff, gid, L) {
    const start = L.offsets[gid];
    const end = L.offsets[gid + 1];
    if (start === end) return { contours: [], xs: [], ys: [], empty: true };
    const absOff = glyfOff + start;
    if (buf.readInt16BE(absOff) >= 0) {
        const s = parseSimplePoints(buf, glyfOff, absOff);
        return { contours: s.contours, xs: s.xs, ys: s.ys, empty: s.contours.length === 0 };
    }
    const c = analyzeComposite(buf, glyfOff, absOff, L);
    return { contours: c.contours, xs: c.xs, ys: c.ys, empty: c.contours.length === 0 };
}

/** 读取 loca（同时返回 glyf 偏移，便于后续直接使用） */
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
    return { offsets, numGlyphs, fmt, glyfOff: sfnt.tables.get('glyf').offset };
}

/* ------------------------------------------------------------------ *
 * 字符集收集
 * ------------------------------------------------------------------ */

function walkFiles(dir, out) {
    if (!fs.existsSync(dir)) return out;
    for (const name of fs.readdirSync(dir).sort()) {
        const p = path.join(dir, name);
        const st = fs.statSync(p);
        if (st.isDirectory()) walkFiles(p, out);
        else if (st.isFile()) out.push(p);
    }
    return out;
}

/** 扫描 demo 源码，返回 {codepoints:Set, files:[相对路径]} */
function collectFromSources(root) {
    const files = [];
    const indexHtml = path.join(root, 'index.html');
    if (fs.existsSync(indexHtml)) files.push(indexHtml);
    files.push(...walkFiles(path.join(root, 'css'), []));
    files.push(...walkFiles(path.join(root, 'js'), []));
    const codepoints = new Set();
    for (let c = 0x20; c <= 0x7e; c++) codepoints.add(c);          // ASCII 可打印
    for (const f of files) {
        const text = fs.readFileSync(f, 'utf8');
        for (const ch of text) {
            const cp = ch.codePointAt(0);
            if (cp > 0x7e) codepoints.add(cp);
        }
    }

    // Godot 原型也共用这份子集：只收「会渲染」的字符（跳过注释与调试输出），
    // 这样 archive_screen.gd 的「成绩」、settings_screen.gd 的「素净」等
    // Godot 独有文案不会在子集里缺字。
    const godotRoot = path.resolve(root, '../cipher-1958-demo');
    let godotFiles = 0;
    if (fs.existsSync(godotRoot)) {
        const godot = collectGodotChars(godotRoot);
        for (const cp of godot.chars) codepoints.add(cp);
        godotFiles = godot.files.length;
    }

    return {
        codepoints,
        files: files.map(f => path.relative(root, f).split(path.sep).join('/')),
        godotFiles
    };
}

/* ------------------------------------------------------------------ *
 * 子集化主逻辑
 * ------------------------------------------------------------------ */

function subset(src, wanted) {
    const report = { notes: [], dropped: [], composites: 0, compositeComponents: 0 };
    const sfnt = readTables(src);
    const tables = sfnt.tables;

    for (const tag of ['cmap', 'glyf', 'loca', 'head', 'hhea', 'hmtx', 'maxp']) {
        if (!tables.has(tag)) throw new Error(`源字体缺少必需的表：${tag}`);
    }
    if (!tables.has('name') || !tables.has('OS/2') || !tables.has('post')) {
        report.notes.push('源字体缺少 name / OS/2 / post 之一，浏览器可能拒绝加载');
    }

    /* --- 字形数据 --- */
    const loca = readLoca(src);
    const glyfOff = tables.get('glyf').offset;
    const numGlyphs = loca.numGlyphs;

    /* --- cmap --- */
    const cmapInfo = readCmapMap(src, tables.get('cmap'));
    const wantsValid = [...wanted].filter(cp => Number.isInteger(cp) && cp >= 0 && cp <= 0x10ffff
        && !(cp >= 0xd800 && cp <= 0xdfff));
    const mapped = new Map();       // cp -> 旧字形号
    const absent = [];              // 源字体没有该码点（或映射到 .notdef）
    const blank = [];               // 源字体显式映射到空字形（空格、不换行空格等），合法
    for (const cp of wantsValid) {
        const g = cmapInfo.map.get(cp);
        if (g === undefined || g === 0 || g >= numGlyphs) {
            absent.push(cp);
        } else if (loca.offsets[g + 1] <= loca.offsets[g]) {
            // 源字体本身就把该码点映射到零长度字形：空白字符的正常做法，不算缺陷
            blank.push(cp);
            if (cp > 0x7e) report.notes.push(`${fmtHex(cp)} 在源字体中映射到空字形（原样保留为空）`);
        } else {
            mapped.set(cp, g);
        }
    }
    absent.sort((a, b) => a - b);
    blank.sort((a, b) => a - b);
    // 空字形也要进 cmap（否则空格宽度无从而来），但跳过轮廓非空检查
    for (const cp of blank) mapped.set(cp, cmapInfo.map.get(cp));

    /* --- 保留字形集合（含复合字形递归展开） --- */
    const kept = new Set([0]);
    for (const g of mapped.values()) kept.add(g);
    let frontier = [...kept].filter(g => g < numGlyphs
        && loca.offsets[g + 1] > loca.offsets[g]
        && src.readInt16BE(glyfOff + loca.offsets[g]) < 0);
    const seenComposite = new Set(frontier);
    while (frontier.length) {
        const next = [];
        for (const g of frontier) {
            report.composites++;
            const abs = glyfOff + loca.offsets[g];
            const an = analyzeComposite(src, glyfOff, abs, loca);
            for (const comp of an.comps) {
                report.compositeComponents++;
                if (!kept.has(comp.glyphIndex)) kept.add(comp.glyphIndex);
                if (!seenComposite.has(comp.glyphIndex) && comp.glyphIndex < numGlyphs
                    && loca.offsets[comp.glyphIndex + 1] > loca.offsets[comp.glyphIndex]
                    && src.readInt16BE(glyfOff + loca.offsets[comp.glyphIndex]) < 0) {
                    seenComposite.add(comp.glyphIndex);
                    next.push(comp.glyphIndex);
                }
            }
        }
        frontier = next;
    }
    const keptList = [...kept].sort((a, b) => a - b);
    const oldToNew = new Map();
    keptList.forEach((g, i) => oldToNew.set(g, i));
    const newToOld = keptList.slice();

    /* --- 重建 glyf / loca --- */
    const slices = keptList.map(g => {
        const s = loca.offsets[g];
        const e = loca.offsets[g + 1];
        return src.subarray(glyfOff + s, glyfOff + e);
    });
    const glyphBodies = slices.map((slice, i) => {
        const g = newToOld[i];
        if (slice.length === 0) return Buffer.alloc(0);
        if (src.readInt16BE(glyfOff + loca.offsets[g]) >= 0) return Buffer.from(slice);  // 简单字形原样保留
        // 复合字形：改写组件字形号，并复核声明包围盒与实际轮廓是否一致
        const body = Buffer.from(slice);
        const abs = glyfOff + loca.offsets[g];
        const an = analyzeComposite(src, glyfOff, abs, loca);
        for (const comp of an.comps) {
            const rel = comp.gidFieldOff - abs;
            const ng = oldToNew.get(comp.glyphIndex);
            if (ng === undefined) throw new Error(`复合字形 ${g} 的组件 ${comp.glyphIndex} 未被保留`);
            body.writeUInt16BE(ng, rel);
        }
        if (an.contours.length) {
            const bx = [Math.round(Math.min(...an.xs)), Math.round(Math.min(...an.ys)),
                Math.round(Math.max(...an.xs)), Math.round(Math.max(...an.ys))];
            const dec = [an.declared.xMin, an.declared.yMin, an.declared.xMax, an.declared.yMax];
            if (bx.some((v, k) => Math.abs(v - dec[k]) > 1)) {
                report.notes.push(`复合字形 ${g} 声明包围盒 [${dec}] 与实际轮廓 [${bx}] 不一致`
                    + `（旋转/斜切矩阵取整所致，属正常范围）`);
            }
        }
        return body;
    });
    const paddedTotal = glyphBodies.reduce((a, b) => a + b.length + ((4 - (b.length % 4)) % 4), 0);
    const glyfNew = Buffer.alloc(paddedTotal);
    const offsets = [0];
    for (let i = 0; i < glyphBodies.length; i++) {
        glyphBodies[i].copy(glyfNew, offsets[i]);
        offsets.push(offsets[i] + glyphBodies[i].length + ((4 - (glyphBodies[i].length % 4)) % 4));
    }
    const locaNew = Buffer.alloc((glyphBodies.length + 1) * 4);
    for (let i = 0; i <= glyphBodies.length; i++) locaNew.writeUInt32BE(offsets[i], i * 4);

    const emptyGlyphs = glyphBodies.filter(b => b.length === 0).length;

    /* --- maxp --- */
    const maxpNew = Buffer.from(tables.get('maxp').data);
    const oldNumGlyphsInMaxp = maxpNew.readUInt16BE(4);
    if (oldNumGlyphsInMaxp !== numGlyphs) report.notes.push(`maxp.numGlyphs=${oldNumGlyphsInMaxp} 与 loca 推导的 ${numGlyphs} 不一致`);
    maxpNew.writeUInt16BE(glyphBodies.length, 4);

    /* --- hmtx / hhea --- */
    const hmtxOld = tables.get('hmtx').data;
    const hheaOld = tables.get('hhea').data;
    const numHMetrics = hheaOld.readUInt16BE(34);
    const advanceOf = (g) => {
        if (g < numHMetrics) return hmtxOld.readUInt16BE(g * 4);
        if (numHMetrics > 0) return hmtxOld.readUInt16BE((numHMetrics - 1) * 4);
        return 0;
    };
    const lsbOf = (g) => {
        if (g < numHMetrics) return hmtxOld.readInt16BE(g * 4 + 2);
        return hmtxOld.readInt16BE(numHMetrics * 4 + (g - numHMetrics) * 2);
    };
    const hmtxNew = Buffer.alloc(glyphBodies.length * 4);
    for (let i = 0; i < glyphBodies.length; i++) {
        hmtxNew.writeUInt16BE(advanceOf(newToOld[i]), i * 4);
        hmtxNew.writeInt16BE(lsbOf(newToOld[i]), i * 4 + 2);
    }
    const hheaNew = Buffer.from(hheaOld);
    hheaNew.writeUInt16BE(glyphBodies.length, 34);

    /* --- cmap --- */
    const cmapEntries = [...mapped.entries()]
        .map(([cp, g]) => ({ cp, gid: oldToNew.get(g) }))
        .filter(e => e.cp <= 0xffff && e.gid !== undefined)
        .sort((a, b) => a.cp - b.cp);
    const cmap4 = buildCmapFormat4(cmapEntries);
    const cmapNew = Buffer.alloc(12 + cmap4.table.length);
    cmapNew.writeUInt16BE(0, 0);            // version
    cmapNew.writeUInt16BE(1, 2);            // numTables
    cmapNew.writeUInt16BE(3, 4);            // platformID = Windows
    cmapNew.writeUInt16BE(1, 6);            // encodingID = Unicode BMP
    cmapNew.writeUInt32BE(12, 8);           // 子表偏移
    cmap4.table.copy(cmapNew, 12);

    /* --- head --- */
    const headNew = Buffer.from(tables.get('head').data);
    if (headNew.readUInt32BE(12) !== HEAD_MAGIC) report.notes.push('head.magicNumber 不是 0x5F0F3CF5（源字体已异常）');
    const oldLocaFmt = headNew.readInt16BE(50);
    headNew.writeInt16BE(1, 50);            // indexToLocFormat = 1（long）
    headNew.writeUInt32BE(0, 8);            // checkSumAdjustment 先清零，由 buildSfnt 回填

    /* --- 组装 --- */
    const replaced = new Map([
        ['glyf', glyfNew], ['loca', locaNew], ['maxp', maxpNew], ['hmtx', hmtxNew],
        ['hhea', hheaNew], ['cmap', cmapNew], ['head', headNew]
    ]);
    const keptTables = [];
    for (const tag of sfnt.order) {
        if (replaced.has(tag)) { keptTables.push({ tag, data: replaced.get(tag) }); continue; }
        const reason = GLYPH_INDEXED_TABLES.get(tag);
        if (reason) { report.dropped.push({ tag, length: tables.get(tag).length, reason }); continue; }
        keptTables.push({ tag, data: Buffer.from(tables.get(tag).data) });
    }

    report.source = {
        size: src.length, numTables: sfnt.numTables, numGlyphs,
        cmapSubtables: cmapInfo.subtables.map(s => `(${s.platform},${s.encoding}) format ${s.format}`),
        locaFormat: oldLocaFmt, numberOfHMetrics: numHMetrics
    };
    report.output = {
        numGlyphs: glyphBodies.length, keptGlyphs: keptList.length, emptyGlyphs,
        numTables: keptTables.length, cmapSegments: cmap4.segCount, newMapping: oldToNew
    };
    report.charset = {
        wanted: wantsValid.length, mapped: mapped.size, absent, blank,
        minCp: wantsValid.length ? Math.min(...wantsValid) : null,
        astral: wantsValid.filter(cp => cp > 0xffff).length
    };
    report.tables = keptTables.map(t => t.tag);
    // 期望 cmap（供自检独立复核）：目标码点 -> 新字形号；blank 为源字体里的合法空字形
    const blankSet = new Set(blank);
    report.expectCmap = cmapEntries.map(e => ({ cp: e.cp, gid: e.gid, blank: blankSet.has(e.cp) }));

    const out = buildSfnt(sfnt.version, keptTables);
    return { buffer: out, report };
}

/* ------------------------------------------------------------------ *
 * 自检
 * ------------------------------------------------------------------ */

/**
 * 校验子集结果，返回问题列表（空数组表示通过）。
 * 检查项见文件头注释；额外接收期望数据以校验 cmap 语义与轮廓非空。
 */
function verifySubset(buf, expect) {
    const problems = [];
    if (buf.length < 12) return ['文件过小'];
    const numTables = buf.readUInt16BE(4);
    const dir = dirFields(numTables);
    if (12 + numTables * 16 > buf.length) return ['表目录越界'];
    if (buf.readUInt16BE(6) !== dir.searchRange) problems.push(`searchRange 不正确（${buf.readUInt16BE(6)} != ${dir.searchRange}）`);
    if (buf.readUInt16BE(8) !== dir.entrySelector) problems.push(`entrySelector 不正确（${buf.readUInt16BE(8)} != ${dir.entrySelector}）`);
    if (buf.readUInt16BE(10) !== dir.rangeShift) problems.push(`rangeShift 不正确（${buf.readUInt16BE(10)} != ${dir.rangeShift}）`);

    const entries = [];
    const spans = [];
    for (let i = 0; i < numTables; i++) {
        const o = 12 + i * 16;
        const tag = buf.toString('latin1', o, o + 4);
        const checksum = buf.readUInt32BE(o + 4);
        const offset = buf.readUInt32BE(o + 8);
        const length = buf.readUInt32BE(o + 12);
        if (offset + length > buf.length) problems.push(`表 ${tag} 越界`);
        else if (offset < 12 + numTables * 16) problems.push(`表 ${tag} 与表目录重叠`);
        if (offset % 4 !== 0) problems.push(`表 ${tag} 未 4 字节对齐（offset=${offset}）`);
        if (i > 0 && tag <= buf.toString('latin1', 12 + (i - 1) * 16, 12 + (i - 1) * 16 + 4)) {
            problems.push(`表目录未按 tag 升序：${tag}`);
        }
        const s = checksumOf(buf, offset, length, tag === 'head');
        if (s !== checksum) problems.push(`表 ${tag} 校验和不符：存储 ${checksum.toString(16)}，计算 ${s.toString(16)}`);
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
    const locaFmt = buf.readInt16BE(head.offset + 50);
    if (locaFmt !== 1) problems.push(`indexToLocFormat=${locaFmt}，本工具应输出 long 格式(1)`);
    if (loca.length !== (numGlyphs + 1) * 4) {
        problems.push(`loca 长度 ${loca.length} 与 numGlyphs ${numGlyphs}(format ${locaFmt}) 不匹配，应为 ${(numGlyphs + 1) * 4}`);
    }
    const locaOffsets = [];
    for (let i = 0; i <= numGlyphs; i++) locaOffsets.push(buf.readUInt32BE(loca.offset + i * 4));
    for (let i = 0; i < numGlyphs; i++) {
        if (locaOffsets[i] > locaOffsets[i + 1]) problems.push(`loca 非单调：glyph ${i}`);
    }
    if (locaOffsets[numGlyphs] !== glyf.length) {
        problems.push(`loca 末项 ${locaOffsets[numGlyphs]} 与 glyf 长度 ${glyf.length} 不一致`);
    }

    const sum = checksumOf(buf, 0, buf.length, false);
    if (sum !== SFNT_CHECKSUM_MAGIC) {
        problems.push(`整文件校验和 ${sum.toString(16)} 应为 ${SFNT_CHECKSUM_MAGIC.toString(16)}`);
    }

    /* 逐码点走一遍新 cmap（独立于构建过程重新解析） */
    const cmap = byTag.get('cmap');
    if (expect && cmap) {
        const numSub = buf.readUInt16BE(cmap.offset + 2);
        const subs = [];
        for (let i = 0; i < numSub; i++) {
            const rec = cmap.offset + 4 + i * 8;
            subs.push({
                platform: buf.readUInt16BE(rec), encoding: buf.readUInt16BE(rec + 2),
                sub: cmap.offset + buf.readUInt32BE(rec + 4)
            });
        }
        if (subs.length !== 1 || subs[0].platform !== 3 || subs[0].encoding !== 1
            || buf.readUInt16BE(subs[0].sub) !== 4) {
            problems.push('cmap 不是单个 Windows (3,1) format 4 子表');
        }
        const sub = subs[0].sub;
        const segX2 = buf.readUInt16BE(sub + 6);
        const endO = sub + 14, startO = endO + segX2 + 2, deltaO = startO + segX2, rangeO = deltaO + segX2;
        if (buf.readUInt16BE(endO + (segX2 / 2 - 1) * 2) !== 0xffff) problems.push('cmap 缺少强制的 0xFFFF 终止段');
        for (let s = 0; s < segX2 / 2; s++) {
            if (buf.readUInt16BE(startO + s * 2) > buf.readUInt16BE(endO + s * 2)) problems.push(`cmap 第 ${s} 段 start > end`);
        }
        for (const { cp, gid, blank } of expect.cmapExpect) {
            const g = lookupFormat4(buf, sub, cp);
            if (g !== gid) { problems.push(`cmap 码点 U+${cp.toString(16).toUpperCase()} 解析为 ${g}，期望 ${gid}`); continue; }
            if (blank) continue;                        // 源字体本身即空字形（空格等）
            const start = locaOffsets[g], end = locaOffsets[g + 1];
            if (end <= start) problems.push(`码点 U+${cp.toString(16).toUpperCase()} -> 字形 ${g} 轮廓为空`);
        }
    }
    return problems;
}

/* ------------------------------------------------------------------ *
 * 主流程
 * ------------------------------------------------------------------ */

function fmtHex(cp) {
    return 'U+' + cp.toString(16).toUpperCase().padStart(4, '0');
}

function fmtList(cps, max) {
    const shown = cps.slice(0, max).map(fmtHex).join(' ');
    return cps.length > max ? `${shown} … (共 ${cps.length} 个)` : shown;
}

function usage() {
    console.error('用法：node tools/font-subset.js <输入.ttf> <输出.ttf> [字符集文件或字符串]');
    console.error('  不传字符集时自动扫描 index.html、css/**、js/**（排除 dist）。');
}

function main() {
    const argv = process.argv.slice(2).filter(a => a !== '--self-test');
    const noVerify = argv.includes('--no-verify');
    const args = argv.filter(a => !a.startsWith('--'));
    if (process.argv.includes('--self-test')) return selfTest();
    const [inPath, outPath, charsetArg] = args;
    if (!inPath || !outPath) { usage(); process.exit(1); }

    const root = path.resolve(__dirname, '..');
    let wanted; let sourceDesc;
    if (charsetArg === undefined) {
        const collected = collectFromSources(root);
        wanted = collected.codepoints;
        sourceDesc = `自动扫描 H5 的 ${collected.files.length} 个源码文件`
            + (collected.godotFiles ? ` + Godot 原型 ${collected.godotFiles} 个脚本/场景` : '')
            + `（${collected.files.join(', ')}）`;
    } else if (fs.existsSync(charsetArg) && fs.statSync(charsetArg).isFile()) {
        const text = fs.readFileSync(charsetArg, 'utf8');
        wanted = new Set([...text].map(ch => ch.codePointAt(0)));
        sourceDesc = `字符集文件 ${charsetArg}`;
    } else {
        wanted = new Set([...charsetArg].map(ch => ch.codePointAt(0)));
        sourceDesc = '命令行字符集字符串';
    }

    const src = fs.readFileSync(inPath);
    console.log(`输入：${inPath}`);
    console.log(`  大小 ${(src.length / 1048576).toFixed(2)} MB`);
    console.log(`字符集：${sourceDesc}`);
    console.log(`  目标码点 ${wanted.size} 个`
        + (charsetArg === undefined ? '（含自动加入的 ASCII 可打印 0x20-0x7E）' : ''));

    const { buffer: out, report: rep } = subset(src, wanted);
    console.log(`\n源字体：${rep.source.numTables} 张表，numGlyphs ${rep.source.numGlyphs}，`
        + `loca format ${rep.source.locaFormat}，numberOfHMetrics ${rep.source.numberOfHMetrics}`);
    console.log(`  cmap 子表：${rep.source.cmapSubtables.join('，')}（只取 Windows (3,1) format 4）`);
    console.log(`  复合字形：源字体共 ${rep.composites} 个`
        + `（组件引用 ${rep.compositeComponents} 个，已递归纳入保留集合）`);

    console.log(`\n保留字形：${rep.output.numGlyphs} / ${rep.source.numGlyphs}`
        + `（含 .notdef 与复合组件；其中轮廓为空 ${rep.output.emptyGlyphs} 个）`);
    console.log(`  新映射含 ${rep.output.newMapping.size} 项（旧->新 字形号，按旧字形号升序）`);

    if (rep.dropped.length) {
        console.log('\n丢弃的表：');
        for (const d of rep.dropped) console.log(`  - ${d.tag}（${d.length} 字节）：${d.reason}`);
    } else {
        console.log('\n丢弃的表：无');
    }
    console.log(`保留的表（${rep.tables.length} 张）：${rep.tables.join(' ')}`);
    for (const n of rep.notes) console.log(`  注意：${n}`);

    const absent = rep.charset.absent;
    console.log(`\n源字体缺失的目标字符（${absent.length} 个，浏览器将回退到系统字体，不算失败）：`);
    console.log(absent.length ? '  ' + fmtList(absent, 80) : '  无');
    const blank = rep.charset.blank;
    console.log(`源字体中本就是空字形的目标字符（${blank.length} 个，原样保留空轮廓）：`
        + (blank.length ? '  ' + fmtList(blank, 20) : ' 无'));

    // 期望 cmap：目标码点 -> 由构建期映射推出的新字形号（交给 verifySubset 独立解析新 cmap 对照）
    const cmapExpect = rep.expectCmap;
    const solidExpect = cmapExpect.filter(e => !e.blank).length;
    if (!noVerify) {
        const problems = verifySubset(out, { cmapExpect });
        console.log('\n自检：');
        if (problems.length) {
            for (const p of problems) console.log(`  ✗ ${p}`);
            console.error('自检未通过，未写出文件。');
            process.exit(1);
        }
        console.log('  ✓ 表目录 searchRange/entrySelector/rangeShift 正确');
        console.log('  ✓ 无表越界、无重叠、全部 4 字节对齐');
        console.log('  ✓ 逐表校验和全部正确（head 按 checkSumAdjustment=0 计算）');
        console.log(`  ✓ head.indexToLocFormat = 1，loca 长度 = (numGlyphs+1)*4 = ${(rep.output.numGlyphs + 1) * 4} 且单调`);
        console.log('  ✓ 整文件校验和 = B1B0AFBA');
        console.log(`  ✓ ${cmapExpect.length} 个目标码点经新 cmap 解析到预期字形；`
            + `其中 ${solidExpect} 个轮廓非空，${blank.length} 个为源字体既有的空字形`);
    }

    fs.mkdirSync(path.dirname(path.resolve(outPath)), { recursive: true });
    fs.writeFileSync(outPath, out);

    const sha = crypto.createHash('sha256').update(out).digest('hex');
    console.log(`\n写出 ${outPath}`);
    console.log(`  大小 ${(src.length / 1048576).toFixed(2)} MB -> ${(out.length / 1048576).toFixed(2)} MB`
        + `（${(out.length / 1024).toFixed(1)} KB，为原体的 ${(out.length / src.length * 100).toFixed(2)}%）`);
    console.log(`  sha256 ${sha}`);
}

/* ------------------------------------------------------------------ *
 * 合成字体自测（覆盖复合字形改写路径，源字体本身没有复合字形）
 * ------------------------------------------------------------------ */

function selfTest() {
    const problems = [];
    // 构造：glyph0 空、glyph1/2 简单三角形、glyph3 复合（引用 1 和 2）、glyph4 空
    const simple = (dx) => {
        const b = Buffer.alloc(10 + 4 + 2 + 1 + 2 + 2 + 2);
        let p = 0;
        b.writeInt16BE(1, p); p += 2;                    // numberOfContours
        b.writeInt16BE(dx, p); p += 2;                   // xMin
        b.writeInt16BE(0, p); p += 2;                    // yMin
        b.writeInt16BE(dx + 50, p); p += 2;              // xMax
        b.writeInt16BE(50, p); p += 2;                   // yMax
        b.writeUInt16BE(2, p); p += 2;                   // endPtsOfContours[0]
        b.writeUInt16BE(0, p); p += 2;                   // instructionLength
        b.writeUInt8(0x01, p); p += 1;                   // flag: on-curve, x/y 为 int16
        b.writeUInt8(0x01, p); p += 1;
        b.writeUInt8(0x01, p); p += 1;
        b.writeInt16BE(dx, p); p += 2;                   // x0
        b.writeInt16BE(0, p); p += 2;                    // y0 -> 占位，下面重写
        return b.subarray(0, p);
    };
    const g1 = simple(0);
    const g2 = simple(100);
    // 复合：两组件，WORD args + xy 值
    const mkComposite = (c1, c2) => {
        const b = Buffer.alloc(10 + 2 * (4 + 4) + 2);
        let p = 0;
        b.writeInt16BE(-1, p); p += 2;
        b.writeInt16BE(0, p); p += 2;
        b.writeInt16BE(0, p); p += 2;
        b.writeInt16BE(200, p); p += 2;
        b.writeInt16BE(50, p); p += 2;
        for (const [gid, dx, more] of [[c1, 0, 0x0020], [c2, 100, 0]]) {
            b.writeUInt16BE(0x0003 | more, p); p += 2;   // ARG_1_AND_2_ARE_WORDS|ARGS_ARE_XY_VALUES[|MORE_COMPONENTS]
            b.writeUInt16BE(gid, p); p += 2;
            b.writeInt16BE(dx, p); p += 2;
            b.writeInt16BE(0, p); p += 2;
        }
        return b.subarray(0, p);
    };
    const g3 = mkComposite(1, 2);
    const bodies = [Buffer.alloc(0), Buffer.from(g1), Buffer.from(g2), Buffer.from(g3), Buffer.alloc(0)];
    let total = 0;
    const offs = [0];
    for (const b of bodies) { total += b.length + ((4 - (b.length % 4)) % 4); offs.push(total); }
    const glyf = Buffer.alloc(total);
    bodies.forEach((b, i) => b.copy(glyf, offs[i]));
    const loca = Buffer.alloc((bodies.length + 1) * 4);
    offs.forEach((o, i) => loca.writeUInt32BE(o, i * 4));

    const head = Buffer.alloc(54);
    head.writeUInt32BE(0x00010000, 0); head.writeUInt32BE(HEAD_MAGIC, 12);
    head.writeUInt16BE(1000, 18); head.writeInt16BE(1, 50);
    const hhea = Buffer.alloc(36);
    hhea.writeUInt16BE(800, 4); hhea.writeInt16BE(-200, 6); hhea.writeUInt16BE(bodies.length, 34);
    const maxp = Buffer.alloc(32);
    maxp.writeUInt32BE(0x00010000, 0); maxp.writeUInt16BE(bodies.length, 4);
    const hmtx = Buffer.alloc(bodies.length * 4);
    bodies.forEach((_, i) => { hmtx.writeUInt16BE(500, i * 4); hmtx.writeInt16BE(0, i * 4 + 2); });
    const name = Buffer.alloc(6);
    const post = Buffer.alloc(32); post.writeUInt32BE(0x00030000, 0);
    const os2 = Buffer.alloc(96); os2.writeUInt16BE(4, 0);
    const cmap4 = buildCmapFormat4([
        { cp: 0x41, gid: 1 }, { cp: 0x42, gid: 2 }, { cp: 0x43, gid: 3 }
    ]);
    const cmap = Buffer.alloc(12 + cmap4.table.length);
    cmap.writeUInt16BE(1, 2); cmap.writeUInt16BE(3, 4); cmap.writeUInt16BE(1, 6); cmap.writeUInt32BE(12, 8);
    cmap4.table.copy(cmap, 12);
    const src = buildSfnt(0x00010000, [
        { tag: 'OS/2', data: os2 }, { tag: 'cmap', data: cmap }, { tag: 'glyf', data: glyf },
        { tag: 'head', data: head }, { tag: 'hhea', data: hhea }, { tag: 'hmtx', data: hmtx },
        { tag: 'loca', data: loca }, { tag: 'maxp', data: maxp }, { tag: 'name', data: name },
        { tag: 'post', data: post }
    ]);
    const r = subset(src, new Set([0x41, 0x43]));
    const out = r.buffer;
    const sf = readTables(out);
    const maxpO = sf.tables.get('maxp').offset;
    const newNum = out.readUInt16BE(maxpO + 4);
    if (newNum !== 4) problems.push(`复合展开后应有 4 个字形（.notdef/1/2/3），实际 ${newNum}`);
    // 新字形 3 = 旧字形 3（复合），其组件编号应已改写为 1 与 2
    const locaO = sf.tables.get('loca').offset;
    const glyfO = sf.tables.get('glyf').offset;
    const g3new = out.readUInt32BE(locaO + 3 * 4);
    if (out.readInt16BE(glyfO + g3new) >= 0) problems.push('新字形 3 不是复合字形');
    const c1 = out.readUInt16BE(glyfO + g3new + 12);
    const c2 = out.readUInt16BE(glyfO + g3new + 20);
    if (c1 !== 1 || c2 !== 2) problems.push(`复合组件未正确改写：${c1}, ${c2}`);
    const vp = verifySubset(out, { cmapExpect: [{ cp: 0x41, gid: 1 }, { cp: 0x43, gid: 3 }] });
    problems.push(...vp);
    // 自测字体里 B(0x42) 未纳入目标，应被丢弃
    const gone = lookupFormat4(out, sf.tables.get('cmap').offset + 12, 0x42);
    if (gone !== 0) problems.push('未纳入目标的码点 U+0042 仍可解析，子集化不彻底');

    console.log('合成字体自测（覆盖复合字形组件改写）：');
    if (problems.length) {
        for (const p of problems) console.log(`  ✗ ${p}`);
        process.exit(1);
    }
    console.log('  ✓ 复合字形组件编号已改写，.notdef/组件字形全部保留');
    console.log('  ✓ 子集自检通过，未纳入字符的码点已不可解析');
    console.log(`  ✓ 新字形数 ${newNum}，loca format ${out.readInt16BE(sf.tables.get('head').offset + 50)}`);
}

main();
