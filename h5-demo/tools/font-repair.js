#!/usr/bin/env node
/**
 * 字体修复工具：修复「郭沫若书法字体.ttf」的元数据缺陷，输出可直接用于 Web 的副本。
 *
 *   node tools/font-repair.js <输入.ttf> <输出.ttf>
 *
 * 该字体字形数据（glyf/loca/hmtx/cmap）经逐字形校验完全正常：
 *   - 5828 个简单字形全部可解析，无复合字形、无越界、无轮廓溢出
 *   - 每个字形的实际包围盒与声明包围盒完全一致
 *   - 所有表校验和正确，loca 单调
 * 因此本工具**不触碰任何字形数据**，只重建有问题的元数据表：
 *
 *   1. OS/2.ulUnicodeRange1-4  原值 00000001 080E0000 00000000 00000000
 *      缺少「CJK 统一表意文字(bit 59)」「拉丁 1 补充(bit 1)」「常用标点(bit 31)」
 *      「注音符号(bit 51)」「私用区(bit 60)」「半角及全角形式(bit 68)」，并虚假声明
 *      腓尼基文(bit 58)。真实存在 4883 个汉字却不声明 CJK，会导致部分系统
 *      （DirectWrite / FreeType / Android）判定该字体「不含中文」而整体回退到
 *      系统字体 —— 按码点重算修正。
 *   2. OS/2.xAvgCharWidth        原值 99，实际平均字宽 253.8 —— 按 hmtx 重算。
 *   3. OS/2.ulCodePageRange1     按实际码点覆盖重算。
 *   4. OS/2.version              1 -> 4（补齐 sTypo/win 度量字段，兼容性更好）。
 *   5. name 表                   原表存在空记录与重名：
 *                                - Mac(1,0) 的 nameID 1/3/4/6 长度为 0（空记录）
 *                                - nameID 1 与 nameID 4 同名，且都由
 *                                  「Family + Subfamily」拼成，违反
 *                                  「nameID 4 = 完整名、nameID 1 = 家族名」的规范
 *                                - 缺少 nameID 16/17（Typographic Family/Subfamily）
 *                                现按规范重建：Windows(3,1,1033/2052) + Mac(1,0,0)，
 *                                并补齐中文名与 nameID 16/17。
 *                                （原 Mac 记录为 12 字节布局、languageID 字段含垃圾
 *                                 值，但按 12 字节布局读取即可正确解析。）
 *   6. head.fontRevision         0.0 -> 2.001（可辨识的已修复副本版本号）。
 *   7. head.created/modified     原值为 1904 年（LongDateTime 0/接近 0），
 *                                部分工具会判定字体文件损坏 —— 改为固定时间戳
 *                                （2026-10-18），保证重复生成逐字节一致；否则每次
 *                                font:all 都会改子集字节，Godot 的 .import 侧车跟着失效。
 *
 * 字形数据、cmap、GSUB、hmtx、vhea/vmtx 原样保留（GSUB 为合法的 vert 竖排特性）。
 */
'use strict';

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { UNICODE_RANGES, CODEPAGE_RANGES } = require('./os2-ranges');

const SFNT_CHECKSUM_MAGIC = 0xb1b0afba;

/* ------------------------------------------------------------------ *
 * 基础读写
 * ------------------------------------------------------------------ */

function readTables(buf) {
    if (buf.length < 12) throw new Error('文件过小，不是有效的 sfnt/TTF');
    const version = buf.readUInt32BE(0);
    const numTables = buf.readUInt16BE(4);
    const searchRange = buf.readUInt16BE(6);
    const entrySelector = buf.readUInt16BE(8);
    const rangeShift = buf.readUInt16BE(10);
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
    return { version, numTables, searchRange, entrySelector, rangeShift, tables, order };
}

function buildSfnt(version, tableList) {
    const tables = tableList.slice().sort((a, b) => (a.tag < b.tag ? -1 : a.tag > b.tag ? 1 : 0));
    const numTables = tables.length;
    let entrySelector = 0;
    while ((1 << (entrySelector + 1)) <= numTables) entrySelector++;
    const searchRange = (1 << entrySelector) * 16;
    const rangeShift = numTables * 16 - searchRange;

    const headerSize = 12 + numTables * 16;
    let offset = headerSize;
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
    out.writeUInt16BE(searchRange, 6);
    out.writeUInt16BE(entrySelector, 8);
    out.writeUInt16BE(rangeShift, 10);

    const head = placed.find(p => p.tag === 'head');
    for (let i = 0; i < placed.length; i++) {
        const p = placed[i];
        const o = 12 + i * 16;
        out.write(p.tag, o, 4, 'latin1');
        out.writeUInt32BE(0, o + 4);              // checksum 待填
        out.writeUInt32BE(p.offset, o + 8);
        out.writeUInt32BE(p.length, o + 12);
        p.data.copy(out, p.offset);
    }
    // 逐表校验和：对写出后的实际字节求和（不足 4 字节按 0 补齐）。
    // head 表的目录校验和按「checkSumAdjustment 置 0」计算，避免与下面的
    // file checksum 形成循环依赖（OpenType 规范即如此要求）。
    if (head) out.writeUInt32BE(0, head.offset + 8);
    for (let i = 0; i < placed.length; i++) {
        const p = placed[i];
        let s = 0;
        for (let j = 0; j < p.length; j += 4) {
            const a = out[p.offset + j] || 0;
            const b = out[p.offset + j + 1] || 0;
            const c = out[p.offset + j + 2] || 0;
            const d = out[p.offset + j + 3] || 0;
            s = (s + ((((a << 24) >>> 0) + (b << 16) + (c << 8) + d) >>> 0)) >>> 0;
        }
        out.writeUInt32BE(s, 12 + i * 16 + 4);
    }
    // 最后写入 head.checkSumAdjustment，使整文件校验和等于魔数
    if (head) {
        let sum = 0;
        for (let i = 0; i < total; i += 4) sum = (sum + out.readUInt32BE(i)) >>> 0;
        out.writeUInt32BE((SFNT_CHECKSUM_MAGIC - sum) >>> 0, head.offset + 8);
    }
    return out;
}

/**
 * 校验 sfnt 结果：
 *   1. numTables 派生字段（searchRange/entrySelector/rangeShift）是否正确
 *   2. 每张表是否越界，loca 长度是否与 numGlyphs 匹配
 *   3. 逐表校验和（head 需把 checkSumAdjustment 置 0 后计算）
 *   4. 整文件校验和是否等于 0xB1B0AFBA（此项含 checkSumAdjustment）
 */
function verifySfnt(buf) {
    const problems = [];
    const numTables = buf.readUInt16BE(4);
    let entrySelector = 0;
    while ((1 << (entrySelector + 1)) <= numTables) entrySelector++;
    const searchRange = (1 << entrySelector) * 16;
    if (buf.readUInt16BE(6) !== searchRange) problems.push('searchRange 不正确');
    if (buf.readUInt16BE(8) !== entrySelector) problems.push('entrySelector 不正确');
    if (buf.readUInt16BE(10) !== numTables * 16 - searchRange) problems.push('rangeShift 不正确');

    const entries = [];
    for (let i = 0; i < numTables; i++) {
        const o = 12 + i * 16;
        const tag = buf.toString('latin1', o, o + 4);
        const checksum = buf.readUInt32BE(o + 4);
        const offset = buf.readUInt32BE(o + 8);
        const length = buf.readUInt32BE(o + 12);
        if (offset + length > buf.length) problems.push(`表 ${tag} 越界`);
        entries.push({ tag, checksum, offset, length });
    }
    for (const e of entries) {
        let s = 0;
        for (let j = 0; j < e.length; j += 4) {
            let a = buf[e.offset + j] || 0;
            let b = buf[e.offset + j + 1] || 0;
            let c = buf[e.offset + j + 2] || 0;
            let d = buf[e.offset + j + 3] || 0;
            if (e.tag === 'head' && j === 8) { a = 0; b = 0; c = 0; d = 0; }  // checkSumAdjustment 置 0
            s = (s + ((((a << 24) >>> 0) + (b << 16) + (c << 8) + d) >>> 0)) >>> 0;
        }
        if (s !== e.checksum) {
            problems.push(`表 ${e.tag} 校验和不符：存储 ${e.checksum.toString(16)}，计算 ${s.toString(16)}`);
        }
    }
    const maxp = entries.find(e => e.tag === 'maxp');
    const loca = entries.find(e => e.tag === 'loca');
    if (maxp && loca) {
        const numGlyphs = buf.readUInt16BE(maxp.offset + 4);
        const fmt = buf.readInt16BE(entries.find(e => e.tag === 'head').offset + 50);
        const expected = (numGlyphs + 1) * (fmt === 1 ? 4 : 2);
        if (loca.length !== expected) {
            problems.push(`loca 长度 ${loca.length} 与 numGlyphs ${numGlyphs}(format ${fmt}) 不匹配，应为 ${expected}`);
        }
    }
    let sum = 0;
    for (let i = 0; i < buf.length; i += 4) {
        let chunk = 0;
        for (let k = 0; k < 4; k++) chunk = ((chunk << 8) | (buf[i + k] || 0)) >>> 0;
        sum = (sum + chunk) >>> 0;
    }
    if (sum !== SFNT_CHECKSUM_MAGIC) {
        problems.push(`整文件校验和 ${sum.toString(16)} 应为 ${SFNT_CHECKSUM_MAGIC.toString(16)}`);
    }
    return problems;
}

/* ------------------------------------------------------------------ *
 * 码点 -> OS/2 位
 * ------------------------------------------------------------------ */

function readCmapCodepoints(buf, tables) {
    const cm = tables.get('cmap');
    if (!cm) throw new Error('缺少 cmap 表');
    const base = cm.offset;
    const numSub = buf.readUInt16BE(base + 2);
    const cps = new Set();
    let usedFormat = null;
    for (let i = 0; i < numSub; i++) {
        const rec = base + 4 + i * 8;
        const platform = buf.readUInt16BE(rec);
        const encoding = buf.readUInt16BE(rec + 2);
        const sub = base + buf.readUInt32BE(rec + 4);
        const format = buf.readUInt16BE(sub);
        // 优先使用 Windows BMP(3,1) / Unicode(0,x) 子表
        const isUnicode = platform === 3 && encoding === 1;
        if (isUnicode && format === 4) {
            const segX2 = buf.readUInt16BE(sub + 6);
            const seg = segX2 / 2;
            const endO = sub + 14;
            const startO = endO + segX2 + 2;
            const deltaO = startO + segX2;
            const rangeO = deltaO + segX2;
            for (let s = 0; s < seg; s++) {
                const end = buf.readUInt16BE(endO + s * 2);
                const start = buf.readUInt16BE(startO + s * 2);
                const delta = buf.readInt16BE(deltaO + s * 2);
                const ro = buf.readUInt16BE(rangeO + s * 2);
                if (start === 0xffff) continue;
                for (let c = start; c <= end && c !== 0xffff; c++) {
                    let g;
                    if (ro === 0) g = (c + delta) & 0xffff;
                    else {
                        const gi = rangeO + s * 2 + ro + (c - start) * 2;
                        if (gi + 2 > buf.length) continue;
                        g = buf.readUInt16BE(gi);
                        if (g) g = (g + delta) & 0xffff;
                    }
                    if (g) cps.add(c);
                }
            }
            usedFormat = 4;
        }
    }
    if (usedFormat === null) throw new Error('未找到可用的 Unicode cmap 子表 (3,1) format 4');
    return cps;
}

function computeRangeBits(cps, table) {
    const bits = [0, 0, 0, 0];
    for (const [bit, lo, hi] of table) {
        for (const c of cps) {
            if (c >= lo && c <= hi) {
                bits[bit >> 5] = (bits[bit >> 5] | (1 << (bit & 31))) >>> 0;
                break;
            }
        }
    }
    return { bits };
}

/* ------------------------------------------------------------------ *
 * name 表重建
 * ------------------------------------------------------------------ */

// Mac 的 languageID 记录为 0（英语）；Windows 用 1033(US) / 2052(zh-CN)
const MAC_LANG = 0;

function buildNameTable(entries) {
    // entries: [{platform, encoding, language, nameId, value}]
    const index = new Map();   // 字符串池去重：platform|encoding|hex -> offset
    const records = [];
    const encode = (e) => {
        if (e.platform === 3) return Buffer.from(e.value, 'utf16le').swap16();
        // Mac Roman：仅用于纯 ASCII
        const ascii = Buffer.from(e.value, 'latin1');
        for (const b of ascii) if (b > 0x7f) throw new Error(`Mac 记录含非 ASCII：${e.value}`);
        return ascii;
    };
    let storageLen = 0;
    const sorted = entries.slice().sort((a, b) =>
        a.platform - b.platform || a.encoding - b.encoding || a.language - b.language || a.nameId - b.nameId);
    for (const e of sorted) {
        const key = `${e.platform}|${e.encoding}|${e.language}|${e.nameId}`;
        if (records.some(r => `${r.e.platform}|${r.e.encoding}|${r.e.language}|${r.e.nameId}` === key)) {
            throw new Error(`重复的 name 记录：${key}`);
        }
        const bytes = encode(e);
        const sKey = `${e.platform}|${e.encoding}|${bytes.toString('hex')}`;
        let off = index.get(sKey);
        if (off === undefined) {
            off = storageLen;
            index.set(sKey, off);
            storageLen += bytes.length;
        }
        records.push({ e, bytes, off });
    }
    const count = records.length;
    const header = 6;
    const recSize = 12;
    const strBase = header + count * recSize;
    const out = Buffer.alloc(strBase + storageLen);
    out.writeUInt16BE(0, 0);            // format 0
    out.writeUInt16BE(count, 2);
    out.writeUInt16BE(strBase, 4);      // stringOffset
    for (let i = 0; i < count; i++) {
        const { e, bytes, off } = records[i];
        const o = header + i * recSize;
        out.writeUInt16BE(e.platform, o);
        out.writeUInt16BE(e.encoding, o + 2);
        out.writeUInt16BE(e.language, o + 4);
        out.writeUInt16BE(e.nameId, o + 6);
        out.writeUInt16BE(bytes.length, o + 8);
        out.writeUInt16BE(off, o + 10);
    }
    // 按首次出现顺序拼接字符串池
    for (const { bytes, off } of records) {
        bytes.copy(out, strBase + off);
    }
    return out;
}

/* ------------------------------------------------------------------ *
 * 主流程
 * ------------------------------------------------------------------ */

function main() {
    const [inPath, outPath] = process.argv.slice(2);
    if (!inPath || !outPath) {
        console.error('用法：node tools/font-repair.js <输入.ttf> <输出.ttf>');
        process.exit(1);
    }
    const src = fs.readFileSync(inPath);
    const sfnt = readTables(src);
    console.log(`读取 ${path.basename(inPath)}：${sfnt.numTables} 张表，${(src.length / 1048576).toFixed(2)} MB`);

    const cps = readCmapCodepoints(src, sfnt.tables);
    console.log(`cmap(3,1) 解析出 ${cps.size} 个码点`);

    const cjk = [...cps].filter(c => c >= 0x4e00 && c <= 0x9fff).length;
    console.log(`  其中 CJK 统一表意文字 ${cjk} 个`);

    const unicodeRanges = computeRangeBits(cps, UNICODE_RANGES);
    const codePages = computeRangeBits(cps, CODEPAGE_RANGES);
    console.log('  OS/2 ulUnicodeRange 修正为：' +
        unicodeRanges.bits.map(b => b.toString(16).toUpperCase().padStart(8, '0')).join(' '));
    console.log('  OS/2 ulCodePageRange 修正为：' +
        codePages.bits.map(b => b.toString(16).toUpperCase().padStart(8, '0')).join(' '));

    const out = new Map();
    for (const [tag, t] of sfnt.tables) out.set(tag, Buffer.from(t.data));

    /* ---- OS/2 ---- */
    if (!out.has('OS/2')) throw new Error('缺少 OS/2 表');
    const os2 = out.get('OS/2');
    const oldUni = [0, 1, 2, 3].map(i => os2.readUInt32BE(42 + i * 4));
    const oldAvg = os2.readInt16BE(2);
    // xAvgCharWidth：按 hmtx 实际平均字宽重算
    const hmtx = out.get('hmtx');
    const hhea = out.get('hhea');
    const numHMetrics = hhea.readUInt16BE(34);
    let sumAdv = 0;
    for (let i = 0; i < numHMetrics; i++) sumAdv += hmtx.readUInt16BE(i * 4);
    const avg = Math.round(sumAdv / numHMetrics);
    let os2New;
    if (os2.length >= 96) {
        // 已是 v2+ 布局，原地改
        os2New = Buffer.from(os2);
    } else if (os2.length >= 86) {
        // v1 (86 字节) -> v4 (96 字节)：在 sTypoLineGap 前插入 usDefaultChar/usBreakChar/usMaxContext
        // v1 布局：... sTypoAscender(68) sTypoDescender(70) sTypoLineGap(72) usWinAscent(74) usWinDescent(76) cp(78..86)
        // v2 布局：... sTypoAscender(68) sTypoDescender(70) sTypoLineGap(72) usWinAscent(74) usWinDescent(76)
        //          ulCodePageRange1(78) ulCodePageRange2(82) sxHeight(86) sCapHeight(88) usDefaultChar(90)
        //          usBreakChar(92) usMaxContext(94)
        os2New = Buffer.alloc(96);
        os2.copy(os2New, 0, 0, 78);
        // 78..86 原为 codePageRange -> 后面统一写入
        os2New.writeUInt16BE(0, 86);   // sxHeight
        os2New.writeUInt16BE(0, 88);   // sCapHeight
        os2New.writeUInt16BE(0x0020, 90); // usDefaultChar
        os2New.writeUInt16BE(0x0020, 92); // usBreakChar
        os2New.writeUInt16BE(2, 94);   // usMaxContext
    } else {
        throw new Error(`OS/2 表长度异常：${os2.length}`);
    }
    os2New.writeUInt16BE(4, 0);             // version 4
    os2New.writeInt16BE(avg, 2);            // xAvgCharWidth
    for (let i = 0; i < 4; i++) os2New.writeUInt32BE(unicodeRanges.bits[i], 42 + i * 4);
    os2New.writeUInt32BE(codePages.bits[0], 78);
    os2New.writeUInt32BE(codePages.bits[1], 82);
    out.set('OS/2', os2New);
    console.log(`  OS/2: version 1 -> 4；xAvgCharWidth ${oldAvg} -> ${avg}（实际平均 ${(sumAdv / numHMetrics).toFixed(1)}）`);
    console.log(`        旧 ulUnicodeRange ${oldUni.map(b => b.toString(16).toUpperCase().padStart(8, '0')).join(' ')}`);

    /* ---- name ---- */
    const FAMILY_ZH = '郭沫若书法字体';
    const FULL_ZH = '郭沫若书法字体 Regular';
    const FAMILY_EN = 'Guo Moruo Calligraphy';
    const entries = [];
    for (const [lang, family, subfamily, full, unique, version, ps, typoFamily] of [
        [1033, FAMILY_ZH, 'Regular', FULL_ZH, 'SCF GuoMoruoShuFa 2.001', 'Version 2.001 (metadata repaired)', 'GuoMoruoShuFaTi', FAMILY_ZH],
        [2052, FAMILY_ZH, 'Regular', FULL_ZH, 'SCF GuoMoruoShuFa 2.001 (zh-CN)', 'Version 2.001 (metadata repaired)', 'GuoMoruoShuFaTi', FAMILY_ZH]
    ]) {
        entries.push(
            { platform: 3, encoding: 1, language: lang, nameId: 1, value: family },
            { platform: 3, encoding: 1, language: lang, nameId: 2, value: subfamily },
            { platform: 3, encoding: 1, language: lang, nameId: 3, value: unique },
            { platform: 3, encoding: 1, language: lang, nameId: 4, value: full },
            { platform: 3, encoding: 1, language: lang, nameId: 5, value: version },
            { platform: 3, encoding: 1, language: lang, nameId: 6, value: ps },
            { platform: 3, encoding: 1, language: lang, nameId: 16, value: typoFamily },
            { platform: 3, encoding: 1, language: lang, nameId: 17, value: subfamily }
        );
    }
    // 版权信息保持原样（保留作者署名）
    const copyZh = '(c) Copyright SCF 2009-2015 书体坊专注书法家字体开发。电话：15050044115 QQ：448488727';
    const copyEn = '(c) Copyright SCF 2009-2015';
    entries.push(
        { platform: 3, encoding: 1, language: 1033, nameId: 0, value: copyEn },
        { platform: 3, encoding: 1, language: 2052, nameId: 0, value: copyZh },
        // Mac 记录仅 ASCII，供老式 CorelDRAW / Office 识别
        { platform: 1, encoding: 0, language: MAC_LANG, nameId: 0, value: copyEn },
        { platform: 1, encoding: 0, language: MAC_LANG, nameId: 1, value: FAMILY_EN },
        { platform: 1, encoding: 0, language: MAC_LANG, nameId: 2, value: 'Regular' },
        { platform: 1, encoding: 0, language: MAC_LANG, nameId: 3, value: 'SCF GuoMoruoShuFa 2.001' },
        { platform: 1, encoding: 0, language: MAC_LANG, nameId: 4, value: `${FAMILY_EN} Regular` },
        { platform: 1, encoding: 0, language: MAC_LANG, nameId: 5, value: 'Version 2.001' },
        { platform: 1, encoding: 0, language: MAC_LANG, nameId: 6, value: 'GuoMoruoShuFaTi' }
    );
    const nameNew = buildNameTable(entries);
    out.set('name', nameNew);
    console.log(`  name: 重建为 ${entries.length} 条记录（原 24 条含空记录与重名），补中文名与 nameID 16/17`);

    /* ---- head ---- */
    const head = out.get('head');
    head.writeUInt32BE(0x00020001, 4);          // fontRevision 2.001 (16.16)
    // 固定为 2026-10-18 00:00:00 UTC（1904-01-01 起算的秒数）。不能用 Date.now()：
    // 否则每次 font:all 都会改 fixed/comp/subset 的字节，Godot 的 .import 侧车与
    // 「两端子集逐字节一致」测试都会无谓地失效。
    const REPAIR_TIME = 3875126400;
    head.writeUInt32BE(REPAIR_TIME, 20);
    head.writeUInt32BE(REPAIR_TIME, 24);
    out.set('head', head);
    console.log('  head: fontRevision 0.0 -> 2.001；created/modified 由 1904 年改为固定时间戳 2026-10-18（可复现）');

    /* ---- 写出 ---- */
    const tableList = [];
    for (const [tag, data] of out) tableList.push({ tag, data });
    const result = buildSfnt(sfnt.version, tableList);

    /* ---- 自检 ---- */
    const problems = verifySfnt(result);
    console.log('\n自检：');
    if (problems.length) {
        for (const p of problems) console.log(`  ✗ ${p}`);
        console.error('自检未通过，未写出文件。');
        process.exit(1);
    }
    console.log('  ✓ 逐表校验和全部正确');
    console.log('  ✓ 整文件校验和 = B1B0AFBA');
    console.log('  ✓ 表目录字段与 loca/numGlyphs 一致，无越界');

    // 字形数据必须与原文件逐字节一致
    const glyphTags = ['glyf', 'loca', 'hmtx', 'cmap', 'GSUB', 'hhea', 'vhea', 'vmtx', 'maxp', 'post'];
    const reparsed = readTables(result);
    for (const tag of glyphTags) {
        const a = sfnt.tables.get(tag);
        const b = reparsed.tables.get(tag);
        if (!a || !b || !a.data.equals(b.data)) {
            console.error(`  ✗ 表 ${tag} 与原始字体不一致，未写出文件。`);
            process.exit(1);
        }
    }
    console.log(`  ✓ ${glyphTags.join('/')} 与原始字体逐字节一致（字形数据未被触碰）`);

    fs.mkdirSync(path.dirname(path.resolve(outPath)), { recursive: true });
    fs.writeFileSync(outPath, result);

    const before = src.length, after = result.length;
    console.log(`\n写出 ${outPath}`);
    console.log(`  大小 ${(before / 1048576).toFixed(2)} MB -> ${(after / 1048576).toFixed(2)} MB`);
    console.log(`  sha256 ${crypto.createHash('sha256').update(result).digest('hex')}`);
}

main();
