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
    // 木头变脆 + 校徽减重后，高吊一发即可砸穿木柱间上沿、整根横梁塌下
    2: [[65, 1]],
    3: [[27.5, 1], [40, 1]],
    4: [[27.5, 1], [40, 1]],
    // 钢材加重（0.0078）后钢板不再被掀翻：高吊越过钢板后逐发补射右侧靶标
    // （木头变脆 + 校徽减重后束搜得到的三发改四发）
    5: [[55, 1], [50, 0.873], [70, 1], [37.5, 0.936]]
};

test('关卡数据：五关齐全且结构合法（无初始重叠、不越界、有目标）', () => {
    assert.equal(Levels.count, 5);
    Levels.list.forEach((level, i) => {
        assert.equal(level.id, i + 1, '关卡 id 应与顺序一致');
        const problems = Levels.validate(level);
        assert.equal(problems.length, 0, `第 ${level.id} 关数据问题：${problems.join('; ')}`);
    });
});

test('关卡文案：标题 / 剧情 / 结语 / 旁白 / 历史背景 / 任务 / 行动建议均有中英双语', () => {
    Levels.list.forEach(level => {
        ['title', 'mission', 'epilogue'].forEach(key => {
            assert.ok(level[key] && level[key].zh && level[key].en,
                `第 ${level.id} 关缺少 ${key} 的双语文本`);
        });
        ['story', 'narration', 'background', 'strategy'].forEach(key => {
            assert.ok(level[key] && Array.isArray(level[key].zh) && level[key].zh.length,
                `第 ${level.id} 关缺少 ${key} 的中文文本`);
            assert.equal(level[key].zh.length, level[key].en.length,
                `第 ${level.id} 关 ${key} 的中英条数应一致`);
        });
        assert.ok(level.story.zh.length >= 3, `第 ${level.id} 关剧情至少 3 段`);
    });
});

test('密信内容：历史背景 / 任务 / 行动建议三块齐全（E-11 / T-2）', () => {
    Levels.list.forEach(level => {
        assert.ok(level.background.zh.length >= 3,
            `第 ${level.id} 封密信的历史背景至少 3 段`);
        assert.ok(level.mission.zh.length >= 12 && /机会/.test(level.mission.zh),
            `第 ${level.id} 封密信的任务要写成含投掷机会的具体目标：${level.mission.zh}`);

        const ACTIONABLE = /(角度|力度|满力|瞄|打|击|撞|滚|补|压|抬|塌|砸)/;
        assert.ok(level.strategy.zh.length >= 2,
            `第 ${level.id} 封密信至少 2 条行动建议`);
        level.strategy.zh.forEach(line => {
            assert.ok(ACTIONABLE.test(line),
                `第 ${level.id} 封密信的行动建议必须可执行（角度 / 力度 / 瞄准点 / 连锁顺序）：${line}`);
        });
    });
});

test('旁白引入：3~5 行，且不出现具体数值、地名、真实姓名与玩法提示（E-6 / E-8）', () => {
    Levels.list.forEach(level => {
        assert.ok(level.narration.zh.length >= 3 && level.narration.zh.length <= 5,
            `第 ${level.id} 封密信的旁白应为 3~5 行`);
        const zhBad = Levels.narrationViolations(level.narration.zh);
        const enBad = Levels.narrationViolations(level.narration.en);
        assert.equal(zhBad.length, 0, `第 ${level.id} 封密信的中文旁白越线：${zhBad.join('；')}`);
        assert.equal(enBad.length, 0, `第 ${level.id} 封密信的英文旁白越线：${enBad.join('；')}`);
    });
});

test('旁白红线本身有效：能抓到数字、地名、姓名与玩法提示', () => {
    assert.ok(Levels.narrationViolations(['1958 年，一批人去了罗布泊。']).length >= 2,
        '应同时抓到数字与地名');
    assert.ok(Levels.narrationViolations(['这一关有三面靶标，注意发射角度。']).length >= 1,
        '应抓到玩法提示');
    assert.equal(Levels.narrationViolations(['风从西北来，吹得帐篷布一直响。']).length, 0,
        '合规的暗示不应被误判');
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

test('结算时序：目标在 ready 阶段被余波摧毁也应立即判胜', () => {
    const sim = new Simulation(Levels.get(1), { seed: 1 });
    for (let i = 0; i < 90; i++) sim.update(1 / 60);
    assert.equal(sim.phase, 'ready');
    // 模拟「回到 ready 后结构继续坍塌压碎最后的目标」：直接摧毁全部目标，不再出手
    sim.world.bodies.filter(b => b.material === 'target').forEach(b => sim.destroyBody(b, false));
    sim.update(1 / 60);
    assert.equal(sim.phase, 'won', '目标清空后应立即结算为 won，不应等下一发');
    assert.ok(sim.result.won);
    assert.equal(sim.result.shotsUsed, 0, '未出手也应判胜');
});

test('结算时序：最后一发要等全场静止才判负，超时强制兜底', () => {
    const sim = new Simulation(Levels.get(1), { seed: 1 });
    for (let i = 0; i < 90; i++) sim.update(1 / 60);
    assert.equal(sim.phase, 'ready');
    // 模拟「最后一发已投出、目标还在但结构仍在动」：shotsLeft=0、settling、让一个构件持续运动
    // （挪到空旷半空并每步钉住位置，避免它真去撞塌结构干扰断言）
    const restless = sim.world.bodies.find(b => !b.isStatic && b.material !== 'target');
    sim.shotsLeft = 0;
    sim.phase = 'settling';
    for (let i = 0; i < 120; i++) {
        restless.x = 100;
        restless.y = 100;
        restless.vx = 500;
        restless.vy = 0;
        sim.fixedStep(1 / 120);
    }
    assert.equal(sim.phase, 'settling', '最后一发：场上还有运动物体时不应判负');
    // 超过 LAST_SHOT_TIMEOUT（60s）后强制结算
    sim.flightTime = 61;
    for (let i = 0; i < 200 && sim.phase === 'settling'; i++) sim.fixedStep(1 / 120);
    assert.equal(sim.phase, 'lost', '最后一发：超时后应强制判负');
});

test('文案渲染：中英切换后取到对应语言', () => {
    const level = Levels.get(1);
    I18n.set('zh');
    assert.ok(I18n.pick(level.title).indexOf('第一封密信') === 0, '标题按 5.2 用「封密信」而不是「关」');
    assert.ok(I18n.pick(level.narration)[0].length > 0);
    I18n.set('en');
    assert.ok(I18n.pick(level.title).indexOf('Letter 1') === 0);
    assert.notEqual(I18n.t('hud.score'), 'hud.score');
    assert.notEqual(I18n.t('hud.score'), I18n.t('hud.shots'));
    I18n.set('zh');
});
