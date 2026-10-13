/**
 * 关卡数据与可通关性回归测试
 *
 * 这里保存的「参考通关路径」由 tools/level-check.js 网格搜索得到：
 * 一旦物理参数或关卡布局被改动导致这些路径失效，测试会立即报警。
 * 需要重新求解时执行：npm run check:levels
 */
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { loadGame } = require('../tools/lib/load-game');

const NS = loadGame();
const { Simulation, Levels, Materials, I18n } = NS;

/** 网格搜索得到的参考通关路径（角度°, 力度 0~1） */
const REFERENCE_PATHS = {
    1: [[27.5, 0.873]],
    2: [[35, 0.873], [15, 1]],
    3: [[27.5, 1]],
    4: [[40, 1], [35, 1]],
    5: [[42.5, 0.936], [42.5, 0.936]]
};

test('关卡数据：五关齐全且结构合法（无初始重叠、不越界、有目标）', () => {
    assert.equal(Levels.count, 5);
    Levels.list.forEach((level, i) => {
        assert.equal(level.id, i + 1, '关卡 id 应与顺序一致');
        const problems = Levels.validate(level);
        assert.equal(problems.length, 0, `第 ${level.id} 关数据问题：${problems.join('; ')}`);
    });
});

test('关卡文案：标题 / 剧情 / 机制 / 结语均有中英双语', () => {
    Levels.list.forEach(level => {
        ['title', 'brief', 'mechanic', 'epilogue'].forEach(key => {
            assert.ok(level[key] && level[key].zh && level[key].en,
                `第 ${level.id} 关缺少 ${key} 的双语文本`);
        });
        assert.ok(Array.isArray(level.story.zh) && level.story.zh.length >= 3,
            `第 ${level.id} 关剧情至少 3 段`);
        assert.equal(level.story.zh.length, level.story.en.length,
            `第 ${level.id} 关中英剧情段落数应一致`);
    });
});

test('关卡难度曲线：星级阈值递增，发射次数在合理区间', () => {
    Levels.list.forEach(level => {
        const [a, b, c] = level.starScores;
        assert.ok(a < b && b < c, `第 ${level.id} 关星级阈值必须递增`);
        assert.ok(level.shots >= 3 && level.shots <= 5, `第 ${level.id} 关发射次数应在 3~5 之间`);
        const targets = level.bodies.filter(x => x.material === 'target').length;
        const reachableScore = targets * Materials.get('target').score +
            NS.SimConst.LEFT_SHOT_BONUS * (level.shots - 1);
        assert.ok(c <= reachableScore + 1200,
            `第 ${level.id} 关三星阈值 ${c} 不应远高于理论最高分`);
    });
});

test('关卡构件：只使用已定义材质，且至少一个目标物', () => {
    Levels.list.forEach(level => {
        const kinds = new Set(level.bodies.map(b => b.material));
        kinds.forEach(k => assert.ok(Materials.get(k), `未知材质 ${k}`));
        assert.ok(kinds.has('target'), `第 ${level.id} 关必须有目标物`);
    });
});

test('可通关性：参考路径能在限定发射次数内通关', () => {
    Levels.list.forEach(level => {
        const path = REFERENCE_PATHS[level.id];
        assert.ok(path && path.length <= level.shots, `第 ${level.id} 关参考路径不应超过发射次数`);

        const sim = new Simulation(level, { seed: 1 });
        for (let i = 0; i < 90; i++) sim.update(1 / 60);     // 开局静置 1.5s

        for (const [angle, power] of path) {
            if (sim.phase !== 'ready' && sim.phase !== 'aiming') break;
            sim.autoShot(angle, power);
        }
        assert.equal(sim.phase, 'won',
            `第 ${level.id} 关参考路径未通关（剩余目标 ${sim.targetsRemaining()}）`);
        assert.equal(sim.targetsRemaining(), 0);
        assert.ok(sim.stars() >= 1, '通关后至少一星');
    });
});

test('文案渲染：中英切换后取到对应语言', () => {
    const level = Levels.get(1);
    I18n.set('zh');
    assert.ok(I18n.pick(level.title).indexOf('第一关') === 0);
    I18n.set('en');
    assert.ok(I18n.pick(level.title).indexOf('Level 1') === 0);
    assert.notEqual(I18n.t('hud.score'), 'hud.score');
    assert.notEqual(I18n.t('hud.score'), I18n.t('hud.shots'));
    I18n.set('zh');
});
