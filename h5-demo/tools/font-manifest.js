#!/usr/bin/env node
/**
 * 字体字表清单生成工具（零依赖，纯 Node 内置模块）。
 *
 *   node tools/font-manifest.js
 *   node tools/font-manifest.js --check     # 只校验现有清单是否与字体一致，不重写
 *   node tools/font-manifest.js --query 密信档案柜   # 查这些字在不在字体里
 *
 * 产出：assets/font-charset.json
 *   把「这款字体到底有哪些字」固化成一份可读、可 diff、可被 agent 直接读取的清单。
 *   字体文件本身不进版本库（体积大），这份清单就是团队与 agent 判断
 *   “某个字能不能用书法字体”的依据，不必去解析 6.5 MB 的 TTF。
 *
 * 清单内容：
 *   - font：家族名、PostScript 名、版本、unitsPerEm、字形数（读自 name/head/maxp 表）
 *   - coverageSource：覆盖面的判定依据。取「字体栈里所有字体」的并集——
 *     子集与完整版在 demo 用字上完全一致，并集就是真实可达的覆盖面
 *   - unicodeBlocks：按 Unicode 区块分组的码点 + 字形号，便于人工快速定位
 *   - codepoints：全部码点的扁平列表（含字符本身，便于直接阅读与复制）
 *   - demoUsage：扫描 demo 源码得到的用字情况，重点给出**字体未收录**的字
 *   - files：字体文件大小与 sha256（字体不在库里，留指纹便于核对换过没有）
 *
 * 换字体后请重跑本脚本（npm run font:manifest），清单与文档一起更新。
 */
'use strict';

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const ROOT = path.resolve(__dirname, '..');
const OUT_REL = 'assets/font-charset.json';
const OUT = path.join(ROOT, OUT_REL);

/** 字体栈（与 css/style.css 的 --font-calligraphy 一致，按优先级） */
const FONT_CHAIN = [
    { family: 'GuoMoruoSubset', file: 'assets/fonts/郭沫若书法字体-subset.ttf', label: '子集（首选，实际下载的就是它）' },
    { family: 'GuoMoruo', file: 'assets/fonts/郭沫若书法字体-comp.ttf', label: '补全版（子集缺失时兜底，含拼合补字）' },
    { family: 'GuoMoruoRaw', file: 'assets/fonts/郭沫若书法字体.ttf', label: '原始版（前两者都缺失时兜底）' }
];

/**
 * Unicode 区块表（仅列与本字体相关的区块，名称沿用 Unicode 官方块名）。
 * 用于把码点分组展示，方便人工按“汉字/标点/假名/全角”定位。
 */
const BLOCKS = [
    ['Basic Latin', 0x0000, 0x007F],
    ['Latin-1 Supplement', 0x0080, 0x00FF],
    ['Latin Extended-A', 0x0100, 0x017F],
    ['Latin Extended-B', 0x0180, 0x024F],
    ['IPA Extensions', 0x0250, 0x02AF],
    ['Spacing Modifier Letters', 0x02B0, 0x02FF],
    ['Combining Diacritical Marks', 0x0300, 0x036F],
    ['Greek and Coptic', 0x0370, 0x03FF],
    ['Cyrillic', 0x0400, 0x04FF],
    ['Cyrillic Supplement', 0x0500, 0x052F],
    ['Armenian', 0x0530, 0x058F],
    ['Hebrew', 0x0590, 0x05FF],
    ['Arabic', 0x0600, 0x06FF],
    ['General Punctuation', 0x2000, 0x206F],
    ['Superscripts and Subscripts', 0x2070, 0x209F],
    ['Currency Symbols', 0x20A0, 0x20CF],
    ['Letterlike Symbols', 0x2100, 0x214F],
    ['Number Forms', 0x2150, 0x218F],
    ['Arrows', 0x2190, 0x21FF],
    ['Mathematical Operators', 0x2200, 0x22FF],
    ['Miscellaneous Technical', 0x2300, 0x23FF],
    ['Box Drawing', 0x2500, 0x257F],
    ['Block Elements', 0x2580, 0x259F],
    ['Geometric Shapes', 0x25A0, 0x25FF],
    ['Miscellaneous Symbols', 0x2600, 0x26FF],
    ['Dingbats', 0x2700, 0x27BF],
    ['CJK Radicals Supplement', 0x2E80, 0x2EFF],
    ['Kangxi Radicals', 0x2F00, 0x2FDF],
    ['CJK Symbols and Punctuation', 0x3000, 0x303F],
    ['Hiragana', 0x3040, 0x309F],
    ['Katakana', 0x30A0, 0x30FF],
    ['Bopomofo', 0x3100, 0x312F],
    ['Hangul Compatibility Jamo', 0x3130, 0x318F],
    ['Kanbun', 0x3190, 0x319F],
    ['Enclosed CJK Letters and Months', 0x3200, 0x32FF],
    ['CJK Compatibility', 0x3300, 0x33FF],
    ['CJK Unified Ideographs Extension A', 0x3400, 0x4DBF],
    ['CJK Unified Ideographs', 0x4E00, 0x9FFF],
    ['Hangul Syllables', 0xAC00, 0xD7AF],
    ['Private Use Area', 0xE000, 0xF8FF],
    ['CJK Compatibility Ideographs', 0xF900, 0xFAFF],
    ['Alphabetic Presentation Forms', 0xFB00, 0xFB4F],
    ['Combining Half Marks', 0xFE20, 0xFE2F],
    ['CJK Compatibility Forms', 0xFE30, 0xFE4F],
    ['Small Form Variants', 0xFE50, 0xFE6F],
    ['Halfwidth and Fullwidth Forms', 0xFF00, 0xFFEF],
    ['Specials', 0xFFF0, 0xFFFF]
];

/* ------------------------------------------------------------------ *
 * TTF 读取（只读 cmap / name / head / maxp / hhea / OS/2）
 * ------------------------------------------------------------------ */

function readTables(buf) {
    if (buf.length < 12) throw new Error('文件过小，不是有效的 sfnt/TTF');
    const numTables = buf.readUInt16BE(4);
    const tables = new Map();
    for (let i = 0; i < numTables; i++) {
        const o = 12 + i * 16;
        const tag = buf.toString('latin1', o, o + 4);
        const offset = buf.readUInt32BE(o + 8);
        const length = buf.readUInt32BE(o + 12);
        if (offset + length > buf.length) throw new Error(`表 ${tag} 越界`);
        tables.set(tag, { tag, offset, length });
    }
    return tables;
}

/** 读 Windows(3,1) format 4 子表，返回 Map<码点, 字形号> */
function readCmap(buf, tables) {
    const cm = tables.get('cmap');
    if (!cm) throw new Error('缺少 cmap 表');
    const base = cm.offset;
    const numSub = buf.readUInt16BE(base + 2);
    const map = new Map();
    let found = false;
    for (let i = 0; i < numSub; i++) {
        const rec = base + 4 + i * 8;
        const platform = buf.readUInt16BE(rec);
        const encoding = buf.readUInt16BE(rec + 2);
        const sub = base + buf.readUInt32BE(rec + 4);
        const format = buf.readUInt16BE(sub);
        if (!(platform === 3 && encoding === 1 && format === 4)) continue;
        found = true;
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
            for (let cp = start; cp <= end && cp !== 0xffff; cp++) {
                let gid;
                if (ro === 0) gid = (cp + delta) & 0xffff;
                else {
                    const gi = rangeO + s * 2 + ro + (cp - start) * 2;
                    if (gi + 2 > buf.length) continue;
                    gid = buf.readUInt16BE(gi);
                    if (gid) gid = (gid + delta) & 0xffff;
                }
                if (gid) map.set(cp, gid);
            }
        }
    }
    if (!found) throw new Error('未找到可用的 cmap 子表 (3,1) format 4');
    return map;
}

/** 读 name 表的若干 nameID（优先 Windows 平台 1033 / 2052） */
function readNames(buf, tables, ids) {
    const nt = tables.get('name');
    const out = {};
    if (!nt) return out;
    const base = nt.offset;
    const count = buf.readUInt16BE(base + 2);
    const strBase = base + buf.readUInt16BE(base + 4);
    for (let i = 0; i < count; i++) {
        const o = base + 6 + i * 12;
        const platform = buf.readUInt16BE(o);
        const encoding = buf.readUInt16BE(o + 2);
        const language = buf.readUInt16BE(o + 4);
        const nameId = buf.readUInt16BE(o + 6);
        const length = buf.readUInt16BE(o + 8);
        const offset = buf.readUInt16BE(o + 10);
        if (!ids.includes(nameId)) continue;
        if (platform !== 3) continue;                  // 只用 Windows 记录
        const raw = buf.subarray(strBase + offset, strBase + offset + length);
        // Windows 平台 name 记录为 UTF-16BE；Node 没有 utf16be 解码器，
        // 先交换字节序再按 utf16le 解码。
        const be = Buffer.from(raw);
        if (be.length % 2) continue;
        be.swap16();
        let value;
        try { value = be.toString('utf16le'); } catch (e) { continue; }
        const key = nameId;
        // 1033(英文) 与 2052(简中) 都保留；同 id 优先取 2052
        if (!(key in out) || language === 2052) out[key] = value;
    }
    return out;
}

function sha256(file) {
    return crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
}

/* ------------------------------------------------------------------ *
 * demo 源码用字扫描（与 tools/font-subset.js 采用同样的范围）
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

/**
 * 去掉 JS 注释，只留代码（含字符串字面量）。
 * 必要性：源码注释里出现的中文（厂商信息、设计说明、曲作者姓名等）并不会渲染，
 * 若一并计入“用字”，未收录清单会出现根本没上屏的字（例如注释里的“吕骥”）。
 * 这是最小可用的词法扫描：正确跳过字符串/模板串/正则，避免把字符串里的 // 当注释。
 */
function stripJsComments(text) {
    let out = '';
    let i = 0;
    const n = text.length;
    let prevMeaningful = '';
    while (i < n) {
        const c = text[i];
        const next = text[i + 1];
        if (c === '/' && next === '/') {
            while (i < n && text[i] !== '\n') i++;
            continue;
        }
        if (c === '/' && next === '*') {
            i += 2;
            while (i < n && !(text[i] === '*' && text[i + 1] === '/')) i++;
            i += 2;
            continue;
        }
        if (c === '"' || c === "'") {
            const quote = c;
            out += c; i++;
            while (i < n) {
                if (text[i] === '\\') { out += text[i] + (text[i + 1] || ''); i += 2; continue; }
                out += text[i];
                if (text[i] === quote) { i++; break; }
                i++;
            }
            prevMeaningful = ')';
            continue;
        }
        if (c === '`') {
            out += c; i++;
            while (i < n) {
                if (text[i] === '\\') { out += text[i] + (text[i + 1] || ''); i += 2; continue; }
                out += text[i];
                if (text[i] === '`') { i++; break; }
                i++;
            }
            prevMeaningful = ')';
            continue;
        }
        if (c === '/' && /[=(,:[!&|?{};+\-*%~^]/.test(prevMeaningful)) {
            // 正则字面量（简化判断：紧跟在运算符/括号之后）
            out += c; i++;
            let inClass = false;
            while (i < n) {
                const d = text[i];
                if (d === '\\') { out += d + (text[i + 1] || ''); i += 2; continue; }
                if (d === '[') inClass = true;
                else if (d === ']') inClass = false;
                else if (d === '/' && !inClass) { out += d; i++; break; }
                else if (d === '\n') break;
                out += d; i++;
            }
            prevMeaningful = ')';
            continue;
        }
        out += c;
        if (!/\s/.test(c)) prevMeaningful = c;
        i++;
    }
    return out;
}

/** 去掉 HTML 注释 */
function stripHtmlComments(text) {
    return text.replace(/<!--[\s\S]*?-->/g, '');
}

/** 去掉 CSS 注释 */
function stripCssComments(text) {
    return text.replace(/\/\*[\s\S]*?\*\//g, '');
}

/**
 * 去掉 CSS 里的字体元数据：@font-face 整块 + 所有 url(...)。
 * 必要性：字体名/文件名里的汉字（如「郭沫若书法字体」的 沫、若）以及 GitHub 链接
 * 都不是渲染到页面上的文字，算进来会让“未收录字”出现假阳性（沫 就属于这种）。
 */
function stripCssMetadata(text) {
    return text
        .replace(/@font-face\s*\{[\s\S]*?\}/g, '')
        .replace(/url\(\s*(['"]?)[^)]*?\1\s*\)/g, 'url()');
}

/**
 * 扫描 demo 源码，返回「会渲染的用字」与「源码出现过的全部用字」两套。
 *   textChars：排除注释后的用字 —— 这是判断“缺字”的依据
 *   allChars ：含注释 —— 仅供排查参考
 */
/**
 * 从 JS 里取出「会渲染到界面上的文字」= 字符串字面量与模板串的内容。
 *
 * 为什么不能只「去注释」：**正则字面量**里也会出现汉字，但那种字是代码不是文案。
 * 典型例子：E-8 红线的违禁实名清单 /(郭沫若|钱学森|…|吕骥|毛泽东)/ ——
 * 它是用来**拦截**文本的，吕骥、沫若 并不上屏，算进来就是假阳性。
 * 另外 `console.*` 调试输出也不上屏，一并排除。
 */
function extractJsText(raw) {
    // 先整段剔除 console.* 调用：debug 日志（如「使用默认存档」）不上屏，
    // 其中的汉字不能算作用字。用「括号配平」的正则吃掉整段调用。
    let text = raw.replace(
        /console\s*\.\s*[A-Za-z_$][\w$]*\s*\(\s*(?:[^()"'`]|'(?:\\.|[^'\\])*'|"(?:\\.|[^"\\])*"|`(?:\\.|[^`\\])*`)*\s*\)/g,
        ''
    );
    let out = '';
    let i = 0;
    const n = text.length;
    let prevMeaningful = '';
    while (i < n) {
        const c = text[i];
        const next = text[i + 1];
        if (c === '/' && next === '/') { while (i < n && text[i] !== '\n') i++; continue; }
        if (c === '/' && next === '*') {
            i += 2;
            while (i < n && !(text[i] === '*' && text[i + 1] === '/')) i++;
            i += 2;
            continue;
        }
        if (c === '"' || c === "'") {
            const quote = c;
            i++;
            while (i < n) {
                if (text[i] === '\\') { out += text[i + 1] || ''; i += 2; continue; }
                if (text[i] === quote) { i++; break; }
                out += text[i]; i++;
            }
            out += '\n';
            prevMeaningful = ')';
            continue;
        }
        if (c === '`') {
            i++;
            while (i < n) {
                if (text[i] === '\\') { out += text[i + 1] || ''; i += 2; continue; }
                if (text[i] === '`') { i++; break; }
                out += text[i]; i++;
            }
            out += '\n';
            prevMeaningful = ')';
            continue;
        }
        // 正则字面量：内容不采集（是代码，不是文案）
        if (c === '/' && /[=(,:[!&|?{};+\-*%~^]/.test(prevMeaningful)) {
            i++;
            let inClass = false;
            while (i < n) {
                const d = text[i];
                if (d === '\\') { i += 2; continue; }
                if (d === '[') inClass = true;
                else if (d === ']') inClass = false;
                else if (d === '/' && !inClass) { i++; break; }
                else if (d === '\n') break;
                i++;
            }
            prevMeaningful = ')';
            continue;
        }
        if (!/\s/.test(c)) prevMeaningful = c;
        i++;
    }
    return out;
}

/**
 * 返回一个文件里「真正会渲染到界面」的文本。
 *   .js   -> 只取字符串字面量 / 模板串内容（见 extractJsText）
 *   .html -> 去掉注释
 *   .css  -> 去掉注释与 @font-face / url() 元数据
 */
function visibleText(file, raw) {
    if (file.endsWith('.js')) return extractJsText(raw);
    if (file.endsWith('.html')) return stripHtmlComments(raw);
    if (file.endsWith('.css')) return stripCssMetadata(stripCssComments(raw));
    return raw;
}

function collectDemoChars() {
    const files = [];
    const indexHtml = path.join(ROOT, 'index.html');
    if (fs.existsSync(indexHtml)) files.push(indexHtml);
    files.push(...walkFiles(path.join(ROOT, 'css'), []));
    files.push(...walkFiles(path.join(ROOT, 'js'), []));

    const textChars = new Set();
    const allChars = new Set();
    for (let cp = 0x20; cp <= 0x7e; cp++) { textChars.add(cp); allChars.add(cp); }

    for (const f of files) {
        const raw = fs.readFileSync(f, 'utf8');
        for (const ch of raw) {
            const cp = ch.codePointAt(0);
            if (cp > 0x7e) allChars.add(cp);
        }
        for (const ch of visibleText(f, raw)) {
            const cp = ch.codePointAt(0);
            if (cp > 0x7e) textChars.add(cp);
        }
    }
    return {
        chars: textChars,
        allChars,
        files: files.map(f => path.relative(ROOT, f).split(path.sep).join('/'))
    };
}

/* ------------------------------------------------------------------ *
 * 清单构建
 * ------------------------------------------------------------------ */

function buildManifest() {
    const available = FONT_CHAIN.filter(f => fs.existsSync(path.join(ROOT, f.file)));
    if (!available.length) {
        throw new Error(
            '未找到任何字体文件。请先把「郭沫若书法字体.ttf」放到仓库根目录，' +
            '再运行 npm run font:all 生成字体，然后重跑本脚本。'
        );
    }

    // 覆盖面 = 字体栈所有字体码点的并集（子集与完整版取并集即真实可达范围）
    const union = new Map();          // cp -> gid（取子集优先的值）
    const perFile = [];
    const inSubset = new Set();
    let fontMeta = null;

    for (const entry of FONT_CHAIN) {
        const abs = path.join(ROOT, entry.file);
        const exists = fs.existsSync(abs);
        if (!exists) {
            perFile.push({ family: entry.family, file: entry.file, label: entry.label, exists: false });
            continue;
        }
        const buf = fs.readFileSync(abs);
        const tables = readTables(buf);
        const map = readCmap(buf, tables);
        const names = readNames(buf, tables, [1, 5, 6, 16]);
        const head = tables.get('head');
        const maxp = tables.get('maxp');

        perFile.push({
            family: entry.family,
            file: entry.file,
            label: entry.label,
            exists: true,
            bytes: buf.length,
            glyphs: maxp ? buf.readUInt16BE(maxp.offset + 4) : null,
            codepoints: map.size,
            sha256: sha256(abs)
        });

        if (!fontMeta) {
            fontMeta = {
                family: names[16] || names[1] || entry.family,
                familyEn: names[1] || entry.family,
                postScriptName: names[6] || null,
                version: names[5] || null,
                unitsPerEm: head ? buf.readUInt16BE(head.offset + 18) : null
            };
        }
        for (const [cp, gid] of map) {
            if (!union.has(cp)) union.set(cp, gid);
            if (entry.family === 'GuoMoruoSubset') inSubset.add(cp);
        }
    }

    // 按区块分组
    const cps = [...union.keys()].sort((a, b) => a - b);
    const blocks = [];
    const covered = new Set(cps);
    for (const [name, lo, hi] of BLOCKS) {
        const list = cps.filter(cp => cp >= lo && cp <= hi);
        if (!list.length) continue;
        blocks.push({
            block: name,
            range: `U+${lo.toString(16).toUpperCase().padStart(4, '0')}-U+${hi.toString(16).toUpperCase().padStart(4, '0')}`,
            count: list.length,
            chars: list.map(cp => String.fromCodePoint(cp)).join(''),
            codepoints: list
        });
    }

    // demo 用字情况
    const demo = collectDemoChars();
    const usedCovered = [];
    const usedMissing = [];
    for (const cp of [...demo.chars].sort((a, b) => a - b)) {
        if (covered.has(cp)) usedCovered.push(cp);
        else usedMissing.push(cp);
    }

    const manifest = {
        $comment: '本文件由 tools/font-manifest.js 自动生成，请勿手工编辑。字体文件本身不进版本库，此清单是判断用字是否可用的依据。',
        generatedAt: new Date().toISOString(),
        generator: 'tools/font-manifest.js',
        font: Object.assign(fontMeta, {
            glyphs: union.size ? (perFile.find(f => f.exists) || {}).glyphs : null
        }),
        coverageSource: {
            note: '覆盖面取字体栈中所有字体的并集；子集与完整版在 demo 用字上完全一致，并集即真实可达范围。',
            chain: FONT_CHAIN.map(f => f.family),
            builtinFallbacks: ['KaiTi', 'STKaiti', '楷体', 'serif']
        },
        summary: {
            codepointsAvailable: cps.length,
            unicodeBlocks: blocks.length,
            cjkUnifiedIdeographs: cps.filter(cp => cp >= 0x4e00 && cp <= 0x9fff).length,
            demoSourceFiles: demo.files.length,
            demoCharsUsed: demo.chars.size,
            demoCharsCovered: usedCovered.length,
            demoCharsMissing: usedMissing.length,
            demoCharsIncludingComments: demo.allChars.size
        },
        files: perFile,
        unicodeBlocks: blocks,
        codepoints: cps.map(cp => ({ cp, char: String.fromCodePoint(cp), gid: union.get(cp), inSubset: inSubset.has(cp) })),
        demoUsage: {
            note: '统计范围：index.html + css/** + js/**（排除 dist/ 与 tools/）。' +
                'missing 为「去掉注释后源码里出现、但字体未收录」的字，会回退到楷体。',
            sourceFiles: demo.files,
            covered: usedCovered.map(cp => String.fromCodePoint(cp)).join(''),
            coveredCount: usedCovered.length,
            /** 这些字 demo 用到了，但字体没有 → 会回退到楷体，不要用在强调文字上 */
            missing: usedMissing.map(cp => ({
                cp,
                char: cp <= 0xffff ? String.fromCodePoint(cp) : null,
                name: (cp <= 0xffff && cp >= 0x20) ? null : `U+${cp.toString(16).toUpperCase()}`
            }))
        }
    };
    return manifest;
}

/* ------------------------------------------------------------------ *
 * 校验 / 查询
 * ------------------------------------------------------------------ */

/** 校验现有清单与字体文件是否一致（换字体后忘了重跑就会被这一步抓到） */
function checkManifest() {
    if (!fs.existsSync(OUT)) {
        console.error(`未找到 ${OUT_REL}，请先运行 node tools/font-manifest.js`);
        process.exit(1);
    }
    const current = JSON.parse(fs.readFileSync(OUT, 'utf8'));
    const fresh = buildManifest();
    const problems = [];

    for (const a of Object.keys(fresh)) {
        if (a === 'generatedAt' || a === '$comment') continue;
        const x = JSON.stringify(current[a]);
        const y = JSON.stringify(fresh[a]);
        if (x !== y) problems.push(`字段 ${a} 与字体不一致`);
    }
    // 字体指纹单独比对，便于给出更明确的提示
    for (const f of fresh.files) {
        const old = (current.files || []).find(o => o.file === f.file);
        if (!old) { problems.push(`清单缺少字体文件记录：${f.file}`); continue; }
        if (f.exists && old.sha256 !== f.sha256) {
            problems.push(`字体已变化（sha256 不同）：${f.file} —— 请重跑 node tools/font-manifest.js`);
        }
    }
    if (problems.length) {
        for (const p of problems) console.error('  ✗ ' + p);
        process.exit(1);
    }
    console.log(`✓ ${OUT_REL} 与当前字体一致（${fresh.summary.codepointsAvailable} 个码点）`);
}

/** 查询若干字是否被字体收录 */
function queryChars(text) {
    if (!fs.existsSync(OUT)) {
        console.error(`未找到 ${OUT_REL}，请先运行 node tools/font-manifest.js`);
        process.exit(1);
    }
    const m = JSON.parse(fs.readFileSync(OUT, 'utf8'));
    const have = new Set(m.codepoints.map(c => c.cp));
    const ok = [], no = [];
    for (const ch of text) {
        const cp = ch.codePointAt(0);
        (have.has(cp) ? ok : no).push(ch);
    }
    console.log(`字体收录 ${m.summary.codepointsAvailable} 个码点；本次查询 ${[...text].length} 字`);
    console.log(`  ✓ 有（${ok.length}）：${ok.join('')}`);
    if (no.length) {
        console.log(`  ✗ 无（${no.length}）：${no.join('')}`);
        console.log(`    无的字会回退到 ${m.coverageSource.builtinFallbacks.join(' / ')}`);
    }
}

/**
 * 逐个排查「未收录字」到底出现在源码哪里，用的是与生成清单完全相同的去注释逻辑，
 * 便于人工复核清单结论（例如确认某个字确实在会渲染的字符串里，而不是注释）。
 */
function explainChars(text) {
    const m = JSON.parse(fs.readFileSync(OUT, 'utf8'));
    const have = new Set(m.codepoints.map(c => c.cp));
    // 不带参数时排查清单里列出的全部未收录字；非 BMP 字保留完整代理对，别按码元拆开
    const targets = text
        ? [...text]
        : m.demoUsage.missing.map(x => (x.char !== null ? x.char : String.fromCodePoint(x.cp)));
    const files = [];
    const indexHtml = path.join(ROOT, 'index.html');
    if (fs.existsSync(indexHtml)) files.push(indexHtml);
    files.push(...walkFiles(path.join(ROOT, 'css'), []));
    files.push(...walkFiles(path.join(ROOT, 'js'), []));

    for (const ch of targets) {
        const cp = ch.codePointAt(0);
        const status = have.has(cp) ? '字体有' : '字体没有';
        // 不可见字符（如 ☰ 在某些终端里）直接标注码位，避免看着像空行
        const shown = /[\u0000-\u001f\u007f]/.test(ch) || ch.trim() === '' ? '（不可见/空白）' : ch;
        console.log(`\n「${shown}」U+${cp.toString(16).toUpperCase().padStart(4, '0')} —— ${status}`);
        let hits = 0;
        for (const f of files) {
            const raw = fs.readFileSync(f, 'utf8');
            if (!raw.includes(ch)) continue;
            const stripped = visibleText(f, raw);
            const where = stripped.includes(ch)
                ? '会渲染（去注释后仍在）'
                : (raw.includes(ch) ? '非渲染内容（注释/字体元数据/URL）' : '未出现');
            console.log(`   ${path.relative(ROOT, f)}  ${where}`);
            const lines = stripped.split('\n');
            for (let i = 0; i < lines.length && hits < 2; i++) {
                const at = lines[i].indexOf(ch);
                if (at < 0) continue;
                const from = Math.max(0, at - 24);
                console.log(`      L${i + 1}: …${lines[i].slice(from, at + 25).trim()}…`);
                hits++;
            }
        }
        if (!hits) console.log('   （源码中未找到）');
    }
}

/* ------------------------------------------------------------------ *
 * main
 * ------------------------------------------------------------------ */

function main() {
    const argv = process.argv.slice(2);
    if (argv[0] === '--check') return checkManifest();
    if (argv[0] === '--query') {
        const text = argv.slice(1).join(' ');
        if (!text) { console.error('用法：node tools/font-manifest.js --query 要查的字'); process.exit(1); }
        return queryChars(text);
    }
    if (argv[0] === '--explain') {
        return explainChars(argv.slice(1).join(''));
    }
    if (argv[0] === '--help' || argv[0] === '-h') {
        console.log('用法：');
        console.log('  node tools/font-manifest.js                生成/更新 assets/font-charset.json');
        console.log('  node tools/font-manifest.js --check        校验清单是否与字体一致');
        console.log('  node tools/font-manifest.js --query 字串   查询某串字是否被字体收录');
        console.log('  node tools/font-manifest.js --explain [字] 排查未收录字出现在源码何处');
        return;
    }

    const m = buildManifest();
    fs.mkdirSync(path.dirname(OUT), { recursive: true });
    fs.writeFileSync(OUT, JSON.stringify(m, null, 2) + '\n', 'utf8');

    const kb = (fs.statSync(OUT).size / 1024).toFixed(1);
    console.log(`写出 ${OUT_REL}（${kb} KB）`);
    console.log(`  字体            ${m.font.family}（${m.font.familyEn}）${m.font.version ? ' / ' + m.font.version : ''}`);
    console.log(`  可用码点        ${m.summary.codepointsAvailable}（CJK 统一表意文字 ${m.summary.cjkUnifiedIdeographs}）`);
    console.log(`  Unicode 区块    ${m.summary.unicodeBlocks}`);
    console.log(`  demo 用字       ${m.summary.demoCharsCovered}/${m.summary.demoCharsUsed} 被收录`);
    if (m.summary.demoCharsMissing) {
        const miss = m.demoUsage.missing.map(x => x.char || x.name).join('');
        console.log(`  ✗ 字体未收录    ${m.summary.demoCharsMissing} 字：${miss}`);
        console.log('                  （这些字会回退到楷体，别用在需要书法字形的强调文字上）');
    }
    for (const f of m.files) {
        if (f.exists) console.log(`  文件            ${f.file}  ${(f.bytes / 1024).toFixed(1)} KB  ${f.glyphs} 字形`);
        else console.log(`  文件（缺失）    ${f.file}`);
    }
    console.log('\n提示：换字体后请重跑本脚本，并用 node tools/font-manifest.js --check 校验。');
}

if (require.main === module) main();

module.exports = {
    ROOT,
    walkFiles,
    visibleText,
    collectDemoChars
};
