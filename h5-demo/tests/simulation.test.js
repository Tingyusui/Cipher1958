/**
 * 关卡模拟（游戏规则）单元测试
 */
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { loadGame } = require('../tools/lib/load-game');

const NS = loadGame();
const { Simulation, Levels, SimConst } = NS;

function fresh(levelId, settleSeconds) {
    const sim = new Simulation(Levels.get(levelId), { seed: 1 });
    const steps = Math.round((settleSeconds === undefined ? 1.5 : settleSeconds) * 60);
    for (let i = 0; i < steps; i++) sim.update(1 / 60);
    return sim;
}

test('装载：刚体数量 = 地面 1 + 边界墙 3 + 关卡构件', () => {
    const level = Levels.get(1);
    const sim = new Simulation(level, { seed: 1 });
    assert.equal(sim.world.bodies.length, 1 + 3 + level.bodies.length);
    assert.equal(sim.shotsLeft, level.shots);
    assert.equal(sim.phase, 'ready');
    assert.equal(sim.score, 0);
});

test('边界：满力斜射的投射物不会飞出摄像机范围', () => {
    const sim = new Simulation(Levels.get(1), { seed: 1 });
    sim.aimWithAngle(80, 1);   // 高吊满力：没有天花板时会飞出 y<0
    sim.launch();
    let minY = Infinity, minX = Infinity, maxX = -Infinity;
    for (let i = 0; i < 600; i++) {
        sim.update(1 / 60);
        for (const p of sim.aliveProjectiles()) {
            minY = Math.min(minY, p.y);
            minX = Math.min(minX, p.x);
            maxX = Math.max(maxX, p.x);
        }
    }
    assert.ok(minY >= 0, `投射物不应飞出上边界，最低 y=${minY.toFixed(1)}`);
    assert.ok(minX >= 0 && maxX <= 1280, `投射物不应飞出左右边界，x ∈ [${minX.toFixed(1)}, ${maxX.toFixed(1)}]`);
});

test('开局静置：结构不自行崩塌，也不产生伤害', () => {
    for (const level of Levels.list) {
        const sim = new Simulation(level, { seed: 1 });
        const before = sim.registry.map(b => ({ x: b.x, y: b.y }));
        for (let i = 0; i < 180; i++) sim.update(1 / 60);
        assert.equal(sim.score, 0, `第 ${level.id} 关开局不应得分`);
        assert.equal(sim.targetsRemaining(), level.bodies.filter(b => b.material === 'target').length);
        sim.registry.forEach((b, i) => {
            const moved = Math.hypot(b.x - before[i].x, b.y - before[i].y);
            assert.ok(moved < 25, `第 ${level.id} 关构件 ${b.id} 开局位移过大：${moved.toFixed(1)}px`);
        });
        assert.ok(sim.isWorldQuiet(), `第 ${level.id} 关开局 3 秒后应静止`);
    }
});

test('瞄准：拖动距离被限制在最大拉伸内，力度归一化', () => {
    const sim = fresh(1);
    sim.aimAt(sim.anchor.x - 10000, sim.anchor.y);
    assert.ok(Math.abs(sim.dragLength() - SimConst.MAX_DRAG) < 1e-6);
    assert.equal(sim.power(), 1);

    sim.aimAt(sim.anchor.x - SimConst.MAX_DRAG / 2, sim.anchor.y);
    assert.ok(Math.abs(sim.power() - 0.5) < 1e-6);
});

test('发射：消耗一次机会并进入飞行阶段，速度不超过上限', () => {
    const sim = fresh(1);
    sim.aimWithAngle(45, 1);
    const v = sim.launchVelocity();
    assert.ok(Math.hypot(v.x, v.y) <= SimConst.MAX_SPEED + 1e-6);
    assert.ok(v.x > 0 && v.y < 0, '应当朝右上发射');

    assert.ok(sim.launch());
    assert.equal(sim.phase, 'flying');
    assert.equal(sim.shotsLeft, Levels.get(1).shots - 1);
    assert.equal(sim.projectiles.length, 1);
});

test('发射：拉伸过小视为取消，不消耗机会', () => {
    const sim = fresh(1);
    sim.aimAt(sim.anchor.x - 2, sim.anchor.y);
    assert.equal(sim.launch(), false);
    assert.equal(sim.phase, 'ready');
    assert.equal(sim.shotsLeft, Levels.get(1).shots);
});

test('轨迹预测：返回若干点，且随发射方向上升后下降', () => {
    const sim = fresh(1);
    sim.aimWithAngle(45, 1);
    const pts = sim.predictTrajectory(40);
    assert.ok(pts.length > 5);
    assert.ok(pts[1].x > pts[0].x, '轨迹应向右延伸');
    const apex = Math.min(...pts.map(p => p.y));
    assert.ok(apex < sim.anchor.y, '最高点应高于发射点');
});

test('得分与胜利：击毁全部目标后结算剩余发射奖励并给出星级', () => {
    const level = Levels.get(1);
    const sim = fresh(1);
    sim.aimWithAngle(27.5, 0.873);
    sim.launch();
    for (let i = 0; i < 600 && sim.phase !== 'won' && sim.phase !== 'lost'; i++) sim.update(1 / 60);

    assert.equal(sim.phase, 'won');
    assert.equal(sim.targetsRemaining(), 0);
    const expected = 500 + SimConst.LEFT_SHOT_BONUS * (level.shots - 1);
    assert.ok(sim.score >= expected, `得分应包含剩余发射奖励，实际 ${sim.score}`);
    assert.equal(sim.result.won, true);
    assert.ok(sim.result.stars >= 1 && sim.result.stars <= 3);
});

test('失败：打光所有机会仍有目标存活则判负', () => {
    const sim = fresh(2);
    let shots = 0;
    let guard = 0;
    while (sim.phase !== 'won' && sim.phase !== 'lost' && shots < 10 && guard < 40000) {
        if (sim.phase === 'ready' || sim.phase === 'aiming') {
            sim.aimWithAngle(88, 0.35);     // 近乎垂直向上，几乎不可能命中目标
            sim.launch();
            shots++;
        }
        sim.update(1 / 60);
        guard++;
    }
    assert.equal(sim.phase, 'lost');
    assert.equal(sim.result.won, false);
    assert.equal(sim.result.targetsLeft > 0, true);
});

test('确定性：相同种子与相同操作序列得到完全相同的状态', () => {
    const run = () => {
        const sim = fresh(4);
        [[40, 1], [35, 1]].forEach(([a, p]) => {
            sim.autoShot(a, p);
        });
        return sim.registry.map(b => [b.x.toFixed(6), b.y.toFixed(6), b.removed ? 1 : 0].join(',')).join('|') +
            '#' + sim.score + '#' + sim.phase;
    };
    assert.equal(run(), run());
});

test('状态存取：saveState/loadState 与 clone 等价', () => {
    const sim = fresh(3);
    sim.autoShot(27.5, 1);
    const state = sim.saveState();
    const clone = sim.clone();

    assert.equal(clone.score, sim.score);
    assert.equal(clone.phase, sim.phase);
    assert.equal(clone.shotsLeft, sim.shotsLeft);
    assert.equal(clone.registry.length, sim.registry.length);

    // 继续推进，两者结果一致
    clone.autoShot(30, 0.8);
    sim.loadState(state);
    sim.autoShot(30, 0.8);
    assert.equal(clone.score, sim.score);
    assert.equal(clone.snapshot().targetsRemaining, sim.snapshot().targetsRemaining);
});

test('摧毁灭类型：目标物与构件分别计数', () => {
    const sim = fresh(1);
    let destroyed = 0;
    sim.events.on('destroy', e => { destroyed++; assert.ok(e.material); });
    sim.autoShot(27.5, 0.873);
    assert.ok(destroyed >= 1);
    assert.equal(sim.targetsDestroyed + sim.blocksDestroyed, destroyed);
});
