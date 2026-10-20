#!/usr/bin/env node
/**
 * 书法体覆盖面审计（零依赖）：把「H5 demo」与「Godot 原型」里**真正会渲染**
 * 的文字抽出来，逐码点核对补字版字体是否收录。这是「字体缺失」的回归闸门：
 * 文案加了新字、换字体、改补字规格，任何一端漏字都会在这里变红。
 *
 *   node tools/font-audit.js                 # 审计 H5 + ../cipher-1958-demo
 *   node tools/font-audit.js --h5-only       # 只审计 H5
 *   node tools/font-audit.js --godot-only    # 只审计 Godot 原型
 *   node tools/font-audit.js --json          # 机器可读结果（看板 / CI）
 *   node tools/font-audit.js --font x.ttf    # 审计候选字体（换字前后对比）
 *
 * 判定口径与 tools/font-manifest.js 一致：
 *   - 注释、正则字面量、console / print / push_warning 调试输出不算「会渲染」；
 *   - HTML/CSS/JS 走 font-manifest 的 visibleText（字符串字面量 / 去注释）；
 *   - GDScript 走词法扫描（跳过 # 注释、RegEx.create_from_string、
 *     print / push_* / assert 的参数），.tscn/.tres 只取双引号字符串并跳过资源路径；
 *   - 资源路径、字体文件名、颜色值不算文案。
 *
 * 缺字以退出码 1 结束；缺字位置会打印到「文件:行」。
 */
'use strict';

const fs = require('fs');
const path = require('path');

const fc = require('./font-compose.js');
const { collectDemoChars } = require('./font-manifest.js');

const ROOT = path.resolve(__dirname, '..');
const DEFAULT_GODOT = path.resolve(ROOT, '../cipher-1958-demo');

/** 字体候选与 CSS 字体栈同序：子集（快）→ 补字版（全）→ 修复版 → 原版 */
const FONT_CANDIDATES = [
    'assets/fonts/郭沫若书法字体-subset.ttf',
    'assets/fonts/郭沫若书法字体-comp.ttf',
    'assets/fonts/郭沫若书法字体-fixed.ttf',
    'assets/fonts/郭沫若书法字体.ttf'
];

/* ------------------------------------------------------------------ *
 * 资源路径 / 非文案过滤
 * ------------------------------------------------------------------ */

/** 这些字符串是资源引用或配置值，不渲染到界面 */
function isNonRenderedString(s) {
    if (!s) return true;
    if (/^(res|user|uid):\/\//.test(s)) return true;                 // Godot 资源路径
    if (/\.(ttf|otf|ttc|woff2?|eot|png|jpe?g|webp|svg|gd|gdshader|tscn|tres|import|json|cfg|godot)$/i.test(s)) return true;
    if (/^#[0-9a-f]{3,8}$/i.test(s)) return true;                    // 颜色
    if (/^%[-+0-9.#]*[sdifxXoOeEgGcC]$/.test(s)) return true;        // 格式占位符
    if (/^(zh|en|true|false|null|none|left|right|center|top|bottom)$/i.test(s)) return true;
    return false;
}

/* ------------------------------------------------------------------ *
 * GDScript 词法扫描
 * ------------------------------------------------------------------ */

const SKIP_CALLS = new Set([
    'print', 'print_debug', 'printerr', 'push_warning', 'push_error', 'assert',
    'RegEx.create_from_string'
]);

/**
 * 抽取 GDScript 里可能上屏的字符串字面量。
 * 返回 [{ text, line }]；注释、调试输出、正则实参不返回。
 */
function gdVisibleStrings(raw) {
    const out = [];
    const n = raw.length;
    let i = 0;
    let line = 1;

    const skipQuoted = (j, quote) => {
        // j 指向引号首字符；返回字符串结束后的下标
        const triple = raw.slice(j, j + 3) === quote.repeat(3);
        const q = triple ? quote.repeat(3) : quote;
        j += q.length;
        while (j < n) {
            if (raw[j] === '\\') { j += 2; continue; }
            if (triple ? raw.slice(j, j + 3) === q : raw[j] === q) return j + q.length;
            if (raw[j] === '\n') line++;
            j++;
        }
        return n;
    };

    const skipCall = (j) => {
        // j 指向 '('；括号配平，跳过整段调用（含字符串里的括号）
        let depth = 0;
        while (j < n) {
            const c = raw[j];
            if (c === '"' || c === "'") { j = skipQuoted(j, c); continue; }
            if (c === '#') { while (j < n && raw[j] !== '\n') j++; continue; }
            if (c === '(') depth++;
            else if (c === ')') { depth--; if (depth <= 0) return j + 1; }
            if (c === '\n') line++;
            j++;
        }
        return n;
    };

    while (i < n) {
        const c = raw[i];
        if (c === '#') { while (i < n && raw[i] !== '\n') i++; continue; }

        if (c === '"' || c === "'") {
            const triple = raw.slice(i, i + 3) === c.repeat(3);
            const q = triple ? c.repeat(3) : c;
            const startLine = line;
            i += q.length;
            let s = '';
            while (i < n) {
                if (raw[i] === '\\') {
                    const e = raw[i + 1];
                    if (e === 'n') s += '\n';
                    else if (e === 't') s += '\t';
                    else s += e || '';
                    i += 2;
                    continue;
                }
                if (triple ? raw.slice(i, i + 3) === q : raw[i] === q) { i += q.length; break; }
                if (raw[i] === '\n') line++;
                s += raw[i++];
            }
            out.push({ text: s, line: startLine });
            continue;
        }

        if (/[A-Za-z_]/.test(c)) {
            let j = i;
            while (j < n && /[A-Za-z0-9_]/.test(raw[j])) j++;
            const name = raw.slice(i, j);
            let k = j;
            while (k < n && /\s/.test(raw[k])) k++;
            if (raw[k] === '.') {
                let m = k + 1;
                while (m < n && /[A-Za-z0-9_]/.test(raw[m])) m++;
                const full = name + '.' + raw.slice(k + 1, m);
                k = m;
                while (k < n && /\s/.test(raw[k])) k++;
                if (SKIP_CALLS.has(full) && raw[k] === '(') { i = skipCall(k); continue; }
            } else if (SKIP_CALLS.has(name) && raw[k] === '(') {
                i = skipCall(k);
                continue;
            }
            i = j;
            continue;
        }

        if (c === '\n') line++;
        i++;
    }
    return out;
}

/**
 * .tscn / .tres 只取双引号字符串；跳过 `;` 注释、资源路径与扩展名。
 * 返回 [{ text, line }]。
 */
function tscnVisibleStrings(raw) {
    const out = [];
    const lines = raw.split('\n');
    for (let i = 0; i < lines.length; i++) {
        const line = lines[i];
        if (/^\s*;/.test(line)) continue;
        const re = /"((?:\\.|[^"\\])*)"/g;
        let m;
        while ((m = re.exec(line))) {
            out.push({ text: m[1].replace(/\\(["\\])/g, '$1'), line: i + 1 });
        }
    }
    return out;
}

/* ------------------------------------------------------------------ *
 * Godot 源码用字收集
 * ------------------------------------------------------------------ */

/**
 * 扫描 Godot 原型里会渲染的文字。
 * 返回 { chars:Set<码点>, files:[...], occurrences:Map<码点,[{file,line,text}]> }
 */
function collectGodotChars(projectRoot = DEFAULT_GODOT) {
    const chars = new Set();
    const occurrences = new Map();
    const files = [];
    if (!fs.existsSync(projectRoot)) {
        return { chars, files, occurrences, missingProject: true };
    }

    const walk = (dir) => {
        for (const name of fs.readdirSync(dir).sort()) {
            if (name === '.godot' || name === '.import' || name === 'node_modules' || name === 'debug') continue;
            const p = path.join(dir, name);
            const st = fs.statSync(p);
            if (st.isDirectory()) walk(p);
            else if (st.isFile() && /\.(gd|tscn|tres)$/.test(name)) files.push(p);
        }
    };
    walk(projectRoot);

    for (const f of files) {
        const raw = fs.readFileSync(f, 'utf8');
        const rel = path.relative(projectRoot, f).split(path.sep).join('/');
        const list = f.endsWith('.gd') ? gdVisibleStrings(raw) : tscnVisibleStrings(raw);
        for (const { text, line } of list) {
            if (isNonRenderedString(text)) continue;
            for (const ch of text) {
                const cp = ch.codePointAt(0);
                if (cp <= 0x7e || /\s/.test(ch)) continue;
                chars.add(cp);
                if (!occurrences.has(cp)) occurrences.set(cp, []);
                const arr = occurrences.get(cp);
                if (arr.length < 4) arr.push({ file: rel, line, text: text.slice(0, 80) });
            }
        }
    }
    return { chars, files: files.map(f => path.relative(projectRoot, f).split(path.sep).join('/')), occurrences };
}

/* ------------------------------------------------------------------ *
 * 字体读取
 * ------------------------------------------------------------------ */

function pickFont(explicit) {
    if (explicit) {
        const p = path.resolve(process.cwd(), explicit);
        if (!fs.existsSync(p)) throw new Error(`字体不存在：${p}`);
        return p;
    }
    for (const rel of FONT_CANDIDATES) {
        const p = path.join(ROOT, rel);
        if (fs.existsSync(p)) return p;
    }
    throw new Error('未找到书法字体。先跑 npm run font:all（需要仓库根目录的郭沫若书法字体.ttf）。');
}

/** 返回 { cmap:Map, loca, blank:Set }；blank 为映射到零长度字形的码点 */
function readFont(fontPath) {
    const buf = fs.readFileSync(fontPath);
    const sf = fc.readTables(buf);
    const cmap = fc.readCmapMap(buf, sf.tables.get('cmap')).map;
    const loca = fc.readLoca(buf);
    const blank = new Set();
    for (const [cp, gid] of cmap) {
        if (gid <= 0 || gid >= loca.offsets.length - 1) { blank.add(cp); continue; }
        if (loca.offsets[gid + 1] <= loca.offsets[gid]) blank.add(cp);
    }
    return { buf, cmap, loca, blank };
}

/* ------------------------------------------------------------------ *
 * 审计
 * ------------------------------------------------------------------ */

function audit(opt) {
    const fontPath = pickFont(opt.font);
    const font = readFont(fontPath);
    const result = {
        font: {
            path: path.relative(ROOT, fontPath).split(path.sep).join('/'),
            bytes: fs.statSync(fontPath).size,
            glyphs: font.loca.numGlyphs,
            codepoints: font.cmap.size
        },
        h5: null,
        godot: null,
        ok: true
    };

    if (!opt.godotOnly) {
        const demo = collectDemoChars();
        const missing = [];
        const blank = [];
        for (const cp of [...demo.chars].sort((a, b) => a - b)) {
            if (cp <= 0x7e) continue;
            if (!font.cmap.has(cp)) missing.push(cp);
            else if (font.blank.has(cp)) blank.push(cp);
        }
        result.h5 = {
            files: demo.files.length,
            chars: [...demo.chars].filter(cp => cp > 0x7e).length,
            missing: missing.map(cp => String.fromCodePoint(cp)),
            missingCodepoints: missing,
            blank: blank.map(cp => String.fromCodePoint(cp))
        };
        if (missing.length || blank.length) result.ok = false;
    }

    if (!opt.h5Only) {
        const g = collectGodotChars(opt.godot || DEFAULT_GODOT);
        if (g.missingProject) {
            result.godot = { error: `Godot 工程不存在：${opt.godot || DEFAULT_GODOT}` };
            if (!opt.allowMissingGodot) result.ok = false;
        } else {
            const missing = [];
            const blank = [];
            for (const cp of [...g.chars].sort((a, b) => a - b)) {
                if (!font.cmap.has(cp)) missing.push(cp);
                else if (font.blank.has(cp)) blank.push(cp);
            }
            result.godot = {
                files: g.files.length,
                chars: g.chars.size,
                missing: missing.map(cp => String.fromCodePoint(cp)),
                missingCodepoints: missing,
                blank: blank.map(cp => String.fromCodePoint(cp)),
                occurrences: Object.fromEntries(missing.map(cp => [
                    String.fromCodePoint(cp), g.occurrences.get(cp) || []
                ]))
            };
            if (missing.length || blank.length) result.ok = false;
        }
    }

    return result;
}

/* ------------------------------------------------------------------ *
 * 输出
 * ------------------------------------------------------------------ */

function fmtBytes(n) {
    return n >= 1048576 ? `${(n / 1048576).toFixed(2)} MB` : `${(n / 1024).toFixed(1)} KB`;
}

function printReport(r) {
    console.log(`字体审计：${r.font.path}`);
    console.log(`  ${fmtBytes(r.font.bytes)}，${r.font.glyphs} 字形，${r.font.codepoints} 个码点`);
    for (const key of ['h5', 'godot']) {
        const s = r[key];
        if (!s) continue;
        const label = key === 'h5' ? 'H5 demo ' : 'Godot  ';
        if (s.error) { console.log(`  ${label}  ✗ ${s.error}`); continue; }
        const covered = s.chars - s.missing.length - s.blank.length;
        const mark = (s.missing.length || s.blank.length) ? '✗' : '✓';
        console.log(`  ${label}  ${mark} ${covered}/${s.chars} 个会渲染的字符被收录（${s.files} 个文件）`);
        if (s.missing.length) {
            console.log(`      缺字 ${s.missing.length}：${s.missing.join('')}`);
            for (const ch of s.missing) {
                const occ = s.occurrences && s.occurrences[ch];
                if (!occ || !occ.length) continue;
                for (const o of occ) console.log(`        ${ch}  ${o.file}:${o.line}  ${o.text}`);
            }
        }
        if (s.blank && s.blank.length) {
            console.log(`      空字形 ${s.blank.length}：${s.blank.join('')}（字体把它映射到零长度轮廓，排版会缺字）`);
        }
    }
    if (r.ok) console.log('\n✓ 覆盖完整：两端会渲染的字符都能在书法体里找到非空字形。');
    else console.log('\n✗ 覆盖不完整：按上面的「文件:行」补字或改文案，再跑 npm run font:all。');
}

function usage() {
    console.error('用法：node tools/font-audit.js [--h5-only | --godot-only] [--json]');
    console.error('       [--font <字体.ttf>] [--godot <Godot 工程目录>] [--allow-missing-godot]');
}

function main() {
    const argv = process.argv.slice(2);
    const opt = {
        h5Only: false,
        godotOnly: false,
        json: false,
        font: null,
        godot: null,
        allowMissingGodot: false
    };
    for (let i = 0; i < argv.length; i++) {
        const a = argv[i];
        if (a === '--h5-only') opt.h5Only = true;
        else if (a === '--godot-only') opt.godotOnly = true;
        else if (a === '--json') opt.json = true;
        else if (a === '--font') opt.font = argv[++i];
        else if (a === '--godot') opt.godot = argv[++i];
        else if (a === '--allow-missing-godot') opt.allowMissingGodot = true;
        else if (a === '--help' || a === '-h') { usage(); return; }
        else { usage(); process.exit(2); }
    }
    if (opt.h5Only && opt.godotOnly) {
        console.error('--h5-only 与 --godot-only 不能同时使用。');
        process.exit(2);
    }

    let result;
    try {
        result = audit(opt);
    } catch (e) {
        console.error(`字体审计失败：${e.message}`);
        process.exit(1);
    }

    if (opt.json) {
        console.log(JSON.stringify(result, null, 2));
    } else {
        printReport(result);
    }
    process.exit(result.ok ? 0 : 1);
}

if (require.main === module) main();

module.exports = {
    collectGodotChars,
    gdVisibleStrings,
    tscnVisibleStrings,
    isNonRenderedString,
    audit,
    readFont,
    pickFont,
    FONT_CANDIDATES
};
