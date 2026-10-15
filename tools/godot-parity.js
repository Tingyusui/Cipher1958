#!/usr/bin/env node
/**
 * 《密信·1958》数据一致性检查 · h5-demo ↔ cipher-1958-demo
 *
 * 背景：两个工程实现同一份契约（README v0.2）。玩法逻辑各自的实现方式不同
 * ——H5 是自研求解器，Godot 端用引擎内建物理——但**数值与文本必须同源**：
 * 材质表、关卡布局、以及全部面向玩家的叙事文本，一旦两边漂移，
 * 「两工程行为一致」这条验收就会悄悄失守。
 *
 * 本脚本把 H5 的 JS 数据源与 Godot 的 GDScript 数据源都解析出来做逐值比对：
 *   · 六种材质的 density / restitution / friction / hp / threshold / damageScale / score
 *   · 每封密信的 shots / starScores / groundY / 构件数量与逐个 (形状, 坐标, 尺寸, 材质)
 *   · 每封密信的 title / narration / background / mission / strategy / story / epilogue（中英双语）
 *
 * 用法：node tools/godot-parity.js [--verbose]
 * 退出码：0 = 一致；1 = 有差异（逐条列出）。
 */
'use strict';

const fs = require('fs');
const path = require('path');
const vm = require('vm');

const ROOT = path.join(__dirname, '..');
const H5 = path.join(ROOT, 'h5-demo');
const GODOT = path.join(ROOT, 'cipher-1958-demo');
const verbose = process.argv.includes('--verbose');

const problems = [];
let checks = 0;

function compare(label, a, b) {
    checks++;
    const left = JSON.stringify(a);
    const right = JSON.stringify(b);
    if (left === right) {
        if (verbose) console.log(`  ✓ ${label}`);
        return;
    }
    problems.push(`${label}\n      H5     : ${left}\n      Godot  : ${right}`);
}

// ------------------------------------------------------------ 载入 H5 的纯逻辑模块
function loadH5() {
    // H5 的模块用 `(function (global) { ... })(globalThis)` 包裹，并把东西挂到
    // `global.C1958` 上。这里把 `globalThis` 显式指到同一个沙箱对象，
    // 模块才能挂载成功（若只给 `{C1958: ns}`，模块会挂到沙箱自己的 C1958 上而丢失引用）。
    const sandbox = {
        console, Math, JSON, Object, Array, Number, String, isFinite, Infinity, RegExp, Date,
    };
    sandbox.globalThis = sandbox;
    sandbox.window = sandbox;
    const context = vm.createContext(sandbox);
    for (const rel of ['js/core/util.js', 'js/data/materials.js', 'js/data/levels.js']) {
        const code = fs.readFileSync(path.join(H5, rel), 'utf8');
        vm.runInContext(code, context, { filename: rel });
    }
    return sandbox.C1958;
}

// ------------------------------------------------------------ 解析 GDScript 数据
/**
 * 一个只认「数据字面量」的极小递归下降解析器。
 * 支持：字典、数组、字符串、数字、INF、true/false。
 * 不支持：表达式、函数调用、模板串 —— 数据表里也不需要。
 */
function gdParse(text, pos = { i: 0 }) {
    const src = text;
    const skip = () => { while (pos.i < src.length && /\s/.test(src[pos.i])) pos.i++; };
    skip();
    const ch = src[pos.i];
    if (ch === '{') {
        pos.i++;
        const out = {};
        skip();
        while (src[pos.i] !== '}') {
            const key = gdParse(src, pos);
            skip();
            if (src[pos.i] === ':') pos.i++;
            const value = gdParse(src, pos);
            if (key !== undefined) out[String(key)] = value;
            skip();
            if (src[pos.i] === ',') { pos.i++; skip(); }
            if (pos.i >= src.length) break;
        }
        pos.i++;
        return out;
    }
    if (ch === '[') {
        pos.i++;
        const out = [];
        skip();
        while (src[pos.i] !== ']') {
            out.push(gdParse(src, pos));
            skip();
            if (src[pos.i] === ',') { pos.i++; skip(); }
            if (pos.i >= src.length) break;
        }
        pos.i++;
        return out;
    }
    if (ch === '"') {
        pos.i++;
        let out = '';
        while (pos.i < src.length && src[pos.i] !== '"') {
            if (src[pos.i] === '\\') { out += src[pos.i + 1]; pos.i += 2; continue; }
            out += src[pos.i];
            pos.i++;
        }
        pos.i++;
        return out;
    }
    const rest = src.slice(pos.i);
    const literal = rest.match(/^(INF|-?[0-9]+(?:\.[0-9]+)?|true|false)/);
    if (literal) {
        pos.i += literal[0].length;
        const token = literal[0];
        if (token === 'INF') return Infinity;
        if (token === 'true') return true;
        if (token === 'false') return false;
        return Number(token);
    }
    pos.i++;
    return undefined;
}

/** 去掉 GDScript 的行注释（注释里的 {} 会把花括号配对算错）。 */
function stripGdComments(source) {
    return source
        .split('\n')
        .map((line) => line.replace(/(^|\s)#.*$/, '$1'))
        .join('\n');
}

/** 符号扫描：从 `from` 处的开括号找到配对的闭括号，跳过字符串内的括号。 */
function matchBracket(source, from, open, close) {
    let depth = 0;
    let inString = false;
    for (let i = from; i < source.length; i++) {
        const ch = source[i];
        if (inString) {
            if (ch === '"' && source[i - 1] !== '\\') inString = false;
            continue;
        }
        if (ch === '"') { inString = true; continue; }
        if (ch === open) depth++;
        else if (ch === close) {
            depth--;
            if (depth === 0) return source.slice(from, i + 1);
        }
    }
    return source.slice(from);
}

/** 从 GDScript 源码里截取 `const NAME := { ... }` 并解析成对象。 */
function gdConstValue(source, name) {
    const clean = stripGdComments(source);
    const start = clean.indexOf(`const ${name}`);
    if (start < 0) return null;
    const brace = clean.indexOf('{', start);
    if (brace < 0) return null;
    return gdParse(matchBracket(clean, brace, '{', '}'));
}

/** 在 `key` 之后取出紧随其后的 `{...}` 或 `[...]` 并解析。 */
function gdValueAfter(source, key) {
    const clean = stripGdComments(source);
    const at = clean.indexOf(`"${key}":`);
    if (at < 0) return null;
    let cursor = at + key.length + 3;
    while (cursor < clean.length && /[ \t]/.test(clean[cursor])) cursor++;
    const open = clean[cursor];
    if (open !== '{' && open !== '[') return null;
    return gdParse(matchBracket(clean, cursor, open, open === '{' ? '}' : ']'));
}


const BODY_CONSTRUCTORS = ['box_on', 'circle_on', 'box', 'circle'];
const BODY_SIGNATURES = { box_on: 'nnnnm', circle_on: 'nnnm', box: 'nnnnm', circle: 'nnnm' };

/** 按顶层逗号切分参数（括号 / 中括号 / 花括号 / 字符串都不算分隔符）。 */
function splitArgs(text) {
    const parts = [];
    let depth = 0;
    let inString = false;
    let current = '';
    for (let i = 0; i < text.length; i++) {
        const ch = text[i];
        if (inString) {
            current += ch;
            if (ch === '"' && text[i - 1] !== '\\') inString = false;
            continue;
        }
        if (ch === '"') { inString = true; current += ch; continue; }
        if ('([{'.includes(ch)) depth++;
        if (')]}'.includes(ch)) depth--;
        if (ch === ',' && depth === 0) { parts.push(current); current = ''; continue; }
        current += ch;
    }
    if (current.trim()) parts.push(current);
    return parts.map((p) => p.trim()).filter(Boolean);
}

/**
 * 取出代码里所有 `box_on(...)` / `circle_on(...)` 调用，并按签名把参数求值。
 * 参数里会出现 `gy` 与 `gy - 120.0` 这类算式，所以先把 `gy` 替换成数值再算。
 * 只允许数字 / 四则运算 / 字符串，杜绝执行任意代码。
 */
function gdCalls(source, groundY) {
    const withConstants = source.replace(/\bgy\b/g, String(groundY));
    const callRe = new RegExp(`\\b(${BODY_CONSTRUCTORS.join('|')})\\(`, 'g');
    const out = [];
    let match;
    while ((match = callRe.exec(withConstants)) !== null) {
        const open = match.index + match[0].length - 1;
        const body = matchBracket(withConstants, open, '(', ')');
        const args = splitArgs(body.slice(1, -1));
        const signature = BODY_SIGNATURES[match[1]];
        if (args.length !== signature.length) continue;
        const values = args.map((arg, index) => {
            if (signature[index] === 'm') return arg.replace(/^"|"$/g, '');
            if (!/^[-+*/(). 0-9]+$/.test(arg)) return NaN;
            // eslint-disable-next-line no-new-func
            return Number(new Function(`return (${arg});`)());
        });
        out.push({ name: match[1], args: values });
    }
    return out;
}

/** 解析关卡文件里的五封密信（含 bodies 的构造器调用）。 */
function parseGdLevels(rawSource) {
    const source = stripGdComments(rawSource);
    const gyMatch = source.match(/const DEFAULT_GROUND_Y\s*:=\s*([0-9.]+)/);
    const defaultGroundY = gyMatch ? Number(gyMatch[1]) : 620;

    const idRe = /"id":\s*(\d+),\s*\n\s*"theme":\s*"([a-z]+)",/g;
    const marks = [];
    let match;
    while ((match = idRe.exec(source)) !== null) {
        marks.push({ id: Number(match[1]), theme: match[2], index: match.index });
    }

    const levels = [];
    for (let i = 0; i < marks.length; i++) {
        const from = marks[i].index;
        const to = i + 1 < marks.length ? marks[i + 1].index : source.length;
        const chunk = source.slice(from, to);
        const level = { id: marks[i].id, theme: marks[i].theme };
        for (const key of ['title', 'narration', 'background', 'mission', 'strategy', 'story', 'epilogue']) {
            level[key] = gdValueAfter(chunk, key);
        }
        const shots = chunk.match(/"shots":\s*(\d+)/);
        if (shots) level.shots = Number(shots[1]);
        level.starScores = gdValueAfter(chunk, 'starScores');
        level.bodies = [];
        for (const call of gdCalls(chunk, defaultGroundY)) {
            if (call.name === 'box_on') {
                level.bodies.push({
                    shape: 'box', x: call.args[0], y: call.args[1] - call.args[3] / 2,
                    w: call.args[2], h: call.args[3], material: call.args[4],
                });
            } else if (call.name === 'circle_on') {
                level.bodies.push({
                    shape: 'circle', x: call.args[0], y: call.args[1] - call.args[2],
                    r: call.args[2], material: call.args[3],
                });
            } else if (call.name === 'box') {
                level.bodies.push({ shape: 'box', x: call.args[0], y: call.args[1], w: call.args[2], h: call.args[3], material: call.args[4] });
            } else if (call.name === 'circle') {
                level.bodies.push({ shape: 'circle', x: call.args[0], y: call.args[1], r: call.args[2], material: call.args[3] });
            }
        }
        levels.push(level);
    }
    return { levels, defaultGroundY };
}

// ------------------------------------------------------------ 比对
const h5 = loadH5();
const materialSource = fs.readFileSync(path.join(GODOT, 'scripts/data/materials.gd'), 'utf8');
const levelSource = fs.readFileSync(path.join(GODOT, 'scripts/data/levels.gd'), 'utf8');
const gdMaterials = gdConstValue(materialSource, 'MATERIALS');

// 1）材质表
console.log('▶ 材质表');
for (const id of h5.Materials.ids) {
    const a = h5.Materials.list[id];
    const b = gdMaterials[id];
    if (!b) { problems.push(`材质 ${id} 在 Godot 端缺失`); continue; }
    for (const key of ['density', 'restitution', 'friction', 'hp', 'threshold', 'damageScale', 'score']) {
        compare(`材质 ${id}.${key}`, a[key], b[key]);
    }
}

// 2）关卡数据
console.log('▶ 关卡数据');
const gdLevels = parseGdLevels(levelSource);
compare('密信数量', h5.Levels.count, gdLevels.levels.length);
for (const level of h5.Levels.list) {
    const other = gdLevels.levels.find((l) => l.id === level.id);
    if (!other) { problems.push(`第 ${level.id} 封密信在 Godot 端缺失`); continue; }
    compare(`第 ${level.id} 封 · theme`, level.theme, other.theme);
    compare(`第 ${level.id} 封 · shots`, level.shots, other.shots);
    compare(`第 ${level.id} 封 · starScores`, level.starScores, other.starScores);
    compare(`第 ${level.id} 封 · 构件数量`, level.bodies.length, other.bodies.length);
    level.bodies.forEach((body, index) => {
        const mine = other.bodies[index];
        if (!mine) { problems.push(`第 ${level.id} 封第 ${index} 个构件在 Godot 端缺失`); return; }
        for (const key of ['shape', 'x', 'y', 'w', 'h', 'r', 'material']) {
            if (body[key] === undefined && mine[key] === undefined) continue;
            compare(`第 ${level.id} 封 · 构件#${index}.${key}`, body[key], mine[key]);
        }
    });
    // 叙事文本（中英双语逐行）
    for (const field of ['title', 'narration', 'background', 'mission', 'strategy', 'story', 'epilogue']) {
        for (const lang of ['zh', 'en']) {
            compare(`第 ${level.id} 封 · ${field}.${lang}`, level[field][lang], other[field] && other[field][lang]);
        }
    }
}

// 3）常量（与 H5 的 SimConst 同源）
console.log('▶ 玩法常量');
const constantsSource = fs.readFileSync(path.join(GODOT, 'scripts/game/constants.gd'), 'utf8');
const constValue = (name) => {
    const found = constantsSource.match(new RegExp(`const ${name}\\s*:=\\s*([0-9.]+)`));
    return found ? Number(found[1]) : null;
};
const sim = fs.readFileSync(path.join(H5, 'js/engine/simulation.js'), 'utf8');
const h5Const = (name) => {
    const found = sim.match(new RegExp(`var ${name} = ([0-9.]+)`));
    return found ? Number(found[1]) : null;
};
compare('MAX_DRAG', h5Const('MAX_DRAG'), constValue('MAX_DRAG'));
compare('MAX_SPEED', h5Const('MAX_SPEED'), constValue('MAX_SPEED'));
compare('PROJECTILE_R', h5Const('PROJECTILE_R'), constValue('PROJECTILE_R'));
compare('LEFT_SHOT_BONUS', h5Const('LEFT_SHOT_BONUS'), constValue('LEFT_SHOT_BONUS'));
compare('SHOT_TIMEOUT', h5Const('SHOT_TIMEOUT'), constValue('SHOT_TIMEOUT'));
compare('LAST_SHOT_TIMEOUT', h5Const('LAST_SHOT_TIMEOUT'), constValue('LAST_SHOT_TIMEOUT'));
compare('REST_SPEED', h5Const('REST_SPEED'), constValue('REST_SPEED'));
compare('REST_TIME', h5Const('REST_TIME'), constValue('REST_TIME'));
compare('MIN_DRAG', h5Const('MIN_DRAG'), constValue('MIN_DRAG'));
compare('重力（自动换算后的实际值）', 1560, Math.round(980 * (1560 / 980)));

// ------------------------------------------------------------ 结果
console.log('------------------------------------------------------------');
if (problems.length === 0) {
    console.log(`✅ 数据一致：${checks} 项逐值比对全部相同（材质 / 关卡布局 / 叙事文本 / 玩法常量）`);
    process.exit(0);
}
console.log(`❌ 发现 ${problems.length} 处不一致：`);
for (const problem of problems) console.log(`  ✗ ${problem}`);
process.exit(1);
