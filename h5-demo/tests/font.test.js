/**
 * 补字字体回归测试
 *
 * 守住三件事：
 *   1. 16 个拼合字都真的在字体里、有非空轮廓、落在「密」的排版框内；
 *   2. 补字工艺没有退回归：捏必须是 2 条轮廓（独立扌 + 独立呈），
 *      能/难必须来自「熊/焦」去四点底（轮廓数不再是碎片拼装的 10+ 条）；
 *   3. H5 与 Godot 原型里「会渲染」的字都能在字体里找到——缺字即失败。
 *
 * 字体完整版不入库；1.20 MB 子集入库。没生成 comp 时整组 skip，
 * 不阻塞纯逻辑测试；子集与 Godot 副本不一致会单独报错。
 */
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const fc = require('../tools/font-compose.js');
const { audit } = require('../tools/font-audit.js');
const { gdVisibleStrings, tscnVisibleStrings, isNonRenderedString } = require('../tools/font-audit.js');

const ROOT = path.resolve(__dirname, '..');
const COMP = path.join(ROOT, 'assets/fonts/郭沫若书法字体-comp.ttf');
const SUBSET = path.join(ROOT, 'assets/fonts/郭沫若书法字体-subset.ttf');
const GODOT_SUBSET = path.resolve(ROOT, '../cipher-1958-demo/assets/fonts/郭沫若书法字体-subset.ttf');
const hasFont = fs.existsSync(COMP);
const skip = hasFont ? false : '字体未生成（先跑 npm run font:all）';

function sha256(file) {
    return crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
}

const COMPOSED = '你内哪年拿捏木泥目磨能蘑那陌难☰';

function fontInfo() {
    const buf = fs.readFileSync(COMP);
    const sf = fc.readTables(buf);
    const cmap = fc.readCmapMap(buf, sf.tables.get('cmap')).map;
    const loca = fc.readLoca(buf);
    return { buf, cmap, loca };
}

function pathOf(info, ch) {
    const gid = info.cmap.get(ch.codePointAt(0));
    if (!gid) return null;
    return fc.collectRawPoints(info.buf, info.loca.glyfOff, gid, info.loca);
}

test('补字：16 个字都在 comp 字体里，且轮廓非空', { skip }, () => {
    const info = fontInfo();
    for (const ch of COMPOSED) {
        const p = pathOf(info, ch);
        assert.ok(p, `「${ch}」不在 comp 字体里`);
        assert.ok(p.contours.length > 0, `「${ch}」轮廓为空`);
    }
});

test('补字：每个字都落在「密」的排版框内，且不是被裁掉一半的小字', { skip }, () => {
    const info = fontInfo();
    const frame = fc.glyphBBox(pathOf(info, '密'));
    const fw = frame.x1 - frame.x0;
    const fh = frame.y1 - frame.y0;
    for (const ch of COMPOSED) {
        const bb = fc.glyphBBox(pathOf(info, ch));
        assert.ok(bb.x0 >= frame.x0 - 4 && bb.x1 <= frame.x1 + 4,
            `「${ch}」横向越出排版框：[${bb.x0},${bb.x1}] vs [${frame.x0},${frame.x1}]`);
        assert.ok(bb.y0 >= frame.y0 - 4 && bb.y1 <= frame.y1 + 4,
            `「${ch}」纵向越出排版框：[${bb.y0},${bb.y1}] vs [${frame.y0},${frame.y1}]`);
        assert.ok(bb.x1 - bb.x0 >= fw * 0.5, `「${ch}」宽度不足排版框一半，疑似裁切过度`);
        assert.ok(bb.y1 - bb.y0 >= fh * 0.5, `「${ch}」高度不足排版框一半，疑似裁切过度`);
    }
});

test('补字工艺：捏 = 独立扌 + 呈（2 条轮廓），不再是打/日/土的碎片拼装', { skip }, () => {
    const info = fontInfo();
    const p = pathOf(info, '捏');
    assert.equal(p.contours.length, 2, `捏应有 2 条轮廓，实际 ${p.contours.length} 条`);
});

test('补字工艺：那 必须从「挪」沿高分辨率曲线切，不得用「月」等单字拼', () => {
    const spec = require('../tools/font-compose.spec.js');
    const na = spec.chars.find(c => c.char === '那');
    assert.ok(na, 'spec 缺少「那」');
    assert.equal(na.parts.length, 1, '那 只应从挪切出，不再拼其它部件');
    assert.equal(na.parts[0].donor, '挪');
    assert.ok(Array.isArray(na.parts[0].pick.curve), '那 必须用 pick.curve');
    const curve = na.parts[0].pick.curve;
    assert.ok(curve.length >= 40, `曲线点太少：${curve.length}，至少 40 点`);
    assert.deepEqual(spec.naCurve, curve);
    for (const [x, y] of curve) {
        assert.ok(x >= 0.30 && x <= 0.60, `曲线 x 越出笔缝：${x}`);
        assert.ok(y >= 0 && y <= 1, `曲线 y 越界：${y}`);
    }
    const ys = curve.map(p => p[1]);
    assert.deepEqual(ys, ys.slice().sort((a, b) => b - a), '曲线 y 应从上到下（或可排序）');
});

test('补字工艺：曲线切出的「那」保留足够多轮廓，且没有退化成一条竖线', { skip }, () => {
    const info = fontInfo();
    const p = pathOf(info, '那');
    assert.ok(p.contours.length >= 20,
        `曲线切出的那应由多段轮廓组成，实际 ${p.contours.length} 条`);
    const bb = fc.glyphBBox(p);
    assert.ok(bb.x1 - bb.x0 > 100, `那 宽度异常：${bb.x1 - bb.x0}`);
});

test('补字工艺：陌 = 邝 #0/#2 + 百（按用户要求回退到 v3）', () => {
    const spec = require('../tools/font-compose.spec.js');
    const mo = spec.chars.find(c => c.char === '陌');
    assert.ok(mo, 'spec 缺少「陌」');
    assert.deepEqual(mo.parts.map(p => p.donor), ['邝', '百']);
    assert.deepEqual(mo.parts[0].pick.contours, [0, 2]);
});

test('补字工艺：难 = 又 + 焦的隹，隹宽 0.62 且 shearY 0.10 压平四横', () => {
    const spec = require('../tools/font-compose.spec.js');
    const nan = spec.chars.find(c => c.char === '难');
    assert.ok(nan, 'spec 缺少「难」');
    assert.deepEqual(nan.parts.map(p => p.donor), ['又', '焦']);
    const dst = nan.parts[1].dst;
    assert.ok(dst[2] - dst[0] >= 0.60 && dst[2] - dst[0] <= 0.64, `隹宽度不在 0.62 附近：${dst[2] - dst[0]}`);
    assert.equal(nan.parts[1].shearY, 0.10);
    assert.equal(dst[3] - dst[1], 1.0);
});

test('补字工艺：内 = 冂 + 人（按用户要求回退到 v2，人仍在框内）', () => {
    const spec = require('../tools/font-compose.spec.js');
    const nei = spec.chars.find(c => c.char === '内');
    assert.ok(nei, 'spec 缺少「内」');
    assert.deepEqual(nei.parts.map(p => p.donor), ['冂', '人']);
    assert.deepEqual(nei.parts[1].dst, [0.30, 0.10, 0.72, 0.80]);
});

test('补字工艺：能 来自熊去四点底；难 轮廓数保持个位数', { skip }, () => {
    const info = fontInfo();
    assert.ok(pathOf(info, '能').contours.length <= 9,
        `能应来自「熊」的 7 条轮廓，实际 ${pathOf(info, '能').contours.length} 条`);
    assert.ok(pathOf(info, '难').contours.length <= 12,
        `难 轮廓数应保持个位数，实际 ${pathOf(info, '难').contours.length} 条`);
});

test('覆盖审计：H5 与 Godot 原型会渲染的字都能在 comp 字体里找到', { skip }, () => {
    const r = audit({ font: COMP, h5Only: false, godotOnly: false });
    assert.equal(r.ok, true, JSON.stringify({
        h5: r.h5 && r.h5.missing,
        godot: r.godot && r.godot.missing
    }));
    assert.equal(r.h5.missing.length, 0);
    assert.equal(r.godot.missing.length, 0);
    assert.ok(r.h5.chars > 600, `H5 用字数量异常：${r.h5.chars}`);
    assert.ok(r.godot.chars > 600, `Godot 用字数量异常：${r.godot.chars}`);
});

test('覆盖审计：运行时子集也覆盖 H5 与 Godot 两端（不只是 comp 完整版）', { skip }, () => {
    assert.ok(fs.existsSync(SUBSET), '子集不存在：先跑 npm run font:subset');
    const r = audit({ font: SUBSET, h5Only: false, godotOnly: false });
    assert.equal(r.ok, true, JSON.stringify({
        h5: r.h5 && r.h5.missing,
        godot: r.godot && r.godot.missing
    }));
    assert.equal(r.h5.missing.length, 0);
    assert.equal(r.godot.missing.length, 0);
});

test('两端子集逐字节一致（H5 与 Godot 共用同一份，避免一边漏字）', { skip }, () => {
    assert.ok(fs.existsSync(SUBSET), 'H5 子集不存在');
    assert.ok(fs.existsSync(GODOT_SUBSET), 'Godot 子集不存在：更新后要一起拷贝');
    assert.equal(sha256(SUBSET), sha256(GODOT_SUBSET),
        'H5 与 Godot 的 subset.ttf 不一致：把 H5 生成的新子集拷到 cipher-1958-demo/assets/fonts/');
});

test('GDScript 扫描：注释 / print / 正则实参不算，UI 字符串算', () => {
    const src = [
        '# 注释里的墨尼不算',
        'func _ready():',
        '    print("调试用的彗星")',
        '    var re = RegEx.create_from_string("吕骥|毛泽东")',
        '    label.text = "新的最好成绩"',
        '    var path = "res://assets/fonts/郭沫若书法字体-comp.ttf"'
    ].join('\n');
    const text = gdVisibleStrings(src).filter(x => !isNonRenderedString(x.text)).map(x => x.text).join('');
    assert.ok(text.includes('新的最好成绩'), 'UI 字符串应被采集');
    assert.ok(!text.includes('墨'), '注释不应被采集');
    assert.ok(!text.includes('彗'), 'print 参数不应被采集');
    assert.ok(!text.includes('吕骥'), '正则实参不应被采集');
    assert.ok(!text.includes('郭沫若'), 'res:// 资源路径不应被采集');
});

test('.tscn 扫描：注释 / 资源路径不算，text 属性算', () => {
    const src = [
        '; 墨线边框留在不拉伸的边上',
        '[node name="Label" type="Label"]',
        'text = "最好成绩"',
        'tooltip_text = "素净"',
        'script = ExtResource("res://scripts/ui/label.gd")',
        'texture = ExtResource("res://assets/art/paper.png")'
    ].join('\n');
    const strings = tscnVisibleStrings(src).map(x => x.text);
    assert.deepEqual(strings.filter(s => !isNonRenderedString(s) && /[^\x00-\x7f]/.test(s)), ['最好成绩', '素净']);
});
