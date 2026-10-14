/**
 * 信封界面 / 文案包装的文本级守卫（README v0.2 第 3 章与第 5 章）
 *
 * 这些断言不改玩法，只防止「关卡选择器」与工程化措辞在后续迭代中悄悄回来：
 *   E-1 / E-2  信封界面不得出现翻页箭头、页码、关卡列表、锁定占位
 *   E-11       密信必须有三块：历史背景 / 任务 / 行动建议
 *   E-9 / E-10 旁白写在信封旁边、一次显示完，不得用弹窗与反复点击
 *   E-14 / E-18 「开始行动」一步进入关卡，不插播剧情浮层，并撤净信封界面
 *   5.2 / T-1  玩家可见文本里不得出现「关卡 / 得分 / 解锁 / 通关」等工程化措辞
 *
 * 为什么不测 DOM 行为：H5 的界面层依赖浏览器 DOM，Node 端只加载纯逻辑模块
 * （见 tools/lib/load-game.js）。这里退一步做「结构 + 文案」的静态检查，
 * 真正的交互回归靠 npm start 手测与 tools/ 下的关卡验证。
 */
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { ROOT, loadGame } = require('../tools/lib/load-game');

const html = fs.readFileSync(path.join(ROOT, 'index.html'), 'utf8');
const appJs = fs.readFileSync(path.join(ROOT, 'js', 'ui', 'app.js'), 'utf8');

const NS = loadGame();
const { I18n } = NS;

test('信封界面：页面里没有任何关卡选择器结构（E-1）', () => {
    const banned = [
        'page-indicator',      // 页码 1 / 5
        'prev-level',          // 上一关
        'next-level',          // 下一关
        'letter-nav',          // 翻页导航条
        'level-record',        // 通关星级 / 最佳分（已移入档案）
        'level-brief',
        'mechanic-hint'
    ];
    banned.forEach(token => {
        assert.ok(html.indexOf(token) < 0, `index.html 不应再出现关卡选择器结构：${token}`);
        assert.ok(appJs.indexOf(token) < 0, `app.js 不应再操作关卡选择器：${token}`);
    });
});

test('信封界面：三个互斥状态与密信三块都在页面上（E-3 / E-6 / E-11）', () => {
    ['pickup-stage', 'narration-stage', 'letter-stage'].forEach(cls => {
        assert.ok(html.indexOf(cls) >= 0, `缺少信封界面状态容器：${cls}`);
        assert.ok(appJs.indexOf(cls) >= 0, `js/ui/app.js 未接管状态容器：${cls}`);
    });
    ['letter-background', 'letter-mission', 'letter-strategy'].forEach(id => {
        assert.ok(html.indexOf(id) >= 0, `密信缺少内容区块：${id}`);
    });
});

test('旁白写在信封旁边、一次显示完，没有弹窗与反复点击（E-9 / E-10）', () => {
    // 旁白与信封同处一屏：信封还在，旁白是它旁边的一段文字
    assert.ok(html.indexOf('narration-envelope') >= 0, '旁白状态必须把未拆封的信封留在画面里');
    assert.ok(html.indexOf('narration-side') >= 0, '旁白必须落在信封旁边的文字栏里');
    // 弹窗 / 逐行推进的旧结构必须彻底消失
    ['narration-veil', 'narration-foot', 'narration-progress', 'narration-hint',
        'data-action="narration-next"'].forEach(token => {
        assert.ok(html.indexOf(token) < 0, `旁白不应再有弹窗 / 逐行推进结构：${token}`);
    });
    ['narrationIndex', 'narrationDone', 'pushNarrationLine', 'advanceNarration'].forEach(token => {
        assert.ok(appJs.indexOf(token) < 0, `旁白不应再按点击逐行推进：${token}`);
    });
    assert.ok(/renderNarration\s*:\s*function/.test(appJs), '旁白应一次性渲染全部文字');
    assert.ok(html.indexOf('data-action="open-letter"') >= 0, '旁白旁应给出唯一的「拆封」入口');
});

test('「开始行动」一步进入关卡，不再插播居中剧情浮层（E-14 / E-18）', () => {
    assert.ok(!/StoryOverlay\.open\(\s*'play'/.test(appJs), '进入关卡前不应再打开剧情浮层');
    assert.ok(!/story\.begin/.test(appJs) && !/story\.begin/.test(fs.readFileSync(path.join(ROOT, 'js', 'core', 'i18n.js'), 'utf8')),
        '「出发」这类进关前剧情按钮不应再存在');
    const startCase = appJs.slice(appJs.indexOf("case 'start-level'"));
    assert.ok(startCase.slice(0, 300).indexOf('beginLevel') >= 0,
        '「开始行动」必须直接调用 beginLevel()');
    assert.ok(startCase.slice(0, 300).indexOf('StoryOverlay') < 0,
        '「开始行动」这一支不得再碰剧情浮层');
    // 进入关卡时统一清场：浮层收起 + 信封界面归零（E-18）
    const beginFn = appJs.slice(appJs.indexOf('beginLevel: function'));
    const beginBody = beginFn.slice(0, beginFn.indexOf('updateHud: function'));
    ['StoryOverlay.hide()', 'ResultOverlay.close()', 'EnvelopeScreen.leave(App)'].forEach(token => {
        assert.ok(beginBody.indexOf(token) >= 0, `进入关卡时必须清场：缺少 ${token}`);
    });
    assert.ok(/leave\s*:\s*function/.test(appJs), 'EnvelopeScreen 应提供离开界面的收尾方法');
    assert.ok(/revealed = false/.test(appJs) && /scrollTop = 0/.test(appJs),
        '离开信封界面时信纸的显现状态与滚动位置必须归零');
    // 关卡剧情仍在：改为通关后在档案里重读（B-2）
    assert.ok(/app\.story\.open\(\s*level\s*\)/.test(appJs), '档案重读应保留关卡剧情');
    assert.ok(/story-chapter/.test(html) && /overlay-story/.test(html), '档案重读浮层结构应保留');
});

test('信封界面：队首密信来自存档，界面不再自己记关卡索引（E-2 / E-16）', () => {
    assert.ok(/Save\.queueHead\s*\(/.test(appJs), '信封界面必须用 Save.queueHead() 取当前密信');
    assert.ok(!/EnvelopeScreen\.index\s*=/.test(appJs), '不应再维护信封界面的关卡索引');
    assert.ok(/queueHead/.test(fs.readFileSync(path.join(ROOT, 'js', 'core', 'save.js'), 'utf8')));
});

test('旁白旁的入口是「拆封」，密信页尾是「开始行动」（E-10 / E-14 / 5.2）', () => {
    assert.equal(I18n.strings['narration.open'].zh, '拆封');
    assert.equal(I18n.strings['letter.start'].zh, '开始行动');
    assert.equal(I18n.strings['envelope.start'].zh, '开始阅读');
});

test('玩家可见文案：不出现工程化 / 元游戏措辞（5.2 / T-1）', () => {
    const banned = [
        '关卡', '得分', '分数', '解锁', '通关', '教程',
        '系统', '设置项', '进度条', '加载中', '发射次数', '剩余次数'
    ];
    Object.keys(I18n.strings).forEach(key => {
        const zh = I18n.strings[key].zh || '';
        banned.forEach(word => {
            assert.ok(zh.indexOf(word) < 0, `i18n 文案 ${key} 出现禁用措辞「${word}」：${zh}`);
        });
    });
});

test('主界面文案：信件 / 档案标签与空信封提示齐全（M-2 / M-5）', () => {
    assert.equal(I18n.strings['menu.envelope'].zh, '信件');
    assert.equal(I18n.strings['menu.briefcase'].zh, '档案');
    assert.ok(I18n.strings['menu.envelopeEmpty'].zh.length > 0);
    assert.ok(I18n.strings['briefcase.empty'].zh.length > 0, '无归档时要有空白档案页提示（M-6）');
    // 主界面不再常驻玩法提示（M-4）
    assert.ok(!('menu.hint' in I18n.strings), '主界面不应再挂常驻玩法提示');
    assert.ok(html.indexOf('main-hint') < 0);
});
