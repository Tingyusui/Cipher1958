#!/usr/bin/env node
/**
 * 关卡可通关性验证 / 调参工具
 *
 *   用法：node tools/level-check.js [选项]
 *     --level <N>     只检查第 N 关（默认全部）
 *     --beam <K>      每层保留的最优分支数（默认 3）
 *     --angles <A>    角度采样数（默认 33，覆盖 0°~80°）
 *     --powers <P>    力度采样数（默认 12，覆盖 0.30~1.00）
 *     --settle <S>    开局静置时间（秒，默认 1.5）
 *     --quiet         只输出结论
 *
 * 退出码：0 = 全部关卡可通关且开局稳定；1 = 存在不通过项。
 */
'use strict';

const { loadGame } = require('./lib/load-game');
const NS = loadGame();
const { Levels, Simulation } = NS;

// ===== 参数解析 =====
const argv = process.argv.slice(2);
function arg(name, def) {
    const i = argv.indexOf('--' + name);
    if (i < 0) return def;
    const v = argv[i + 1];
    return v === undefined || v.startsWith('--') ? true : v;
}
const ONLY_LEVEL = arg('level', null);
// 默认束宽 12：木头变脆后第 5 关的通关分支在早期得分上不占优，束宽 3~8 会把它剪掉
const BEAM = Number(arg('beam', 12));
const ANGLE_N = Number(arg('angles', 33));
const POWER_N = Number(arg('powers', 12));
const SETTLE = Number(arg('settle', 1.5));
const QUIET = !!arg('quiet', false);

// ===== 工具函数 =====
function angleGrid() {
    const arr = [];
    const maxA = 80;
    for (let i = 0; i < ANGLE_N; i++) arr.push((i / (ANGLE_N - 1)) * maxA);
    return arr;
}
function powerGrid() {
    const arr = [];
    const minP = 0.30, maxP = 1.0;
    for (let i = 0; i < POWER_N; i++) arr.push(minP + (i / (POWER_N - 1)) * (maxP - minP));
    return arr;
}

/** 开局静置：检查结构是否稳定（不自毁、不明显位移） */
function settleCheck(level) {
    const sim = new Simulation(level, { seed: 1 });
    const start = sim.registry.map(b => ({ id: b.id, x: b.x, y: b.y, material: b.material }));
    const steps = Math.round(SETTLE * 60);
    for (let i = 0; i < steps; i++) sim.update(1 / 60);

    let maxMove = 0, maxMoveBody = null, selfDestroyed = 0;
    sim.registry.forEach((b, i) => {
        if (b.removed) { selfDestroyed++; return; }
        const d = Math.hypot(b.x - start[i].x, b.y - start[i].y);
        if (d > maxMove) { maxMove = d; maxMoveBody = start[i]; }
    });
    return { sim, maxMove, maxMoveBody, selfDestroyed, quiet: sim.isWorldQuiet() };
}

/** 在给定状态上尝试一发，返回结果状态 */
function tryShot(state, angle, power) {
    const sim = state.sim.clone();
    sim.autoShot(angle, power);
    return {
        sim,
        angle,
        power,
        path: state.path.concat([{ angle: +angle.toFixed(2), power: +power.toFixed(3) }]),
        snap: sim.snapshot(),
        depth: state.path.length + 1
    };
}

/** 排序：先看剩余目标数，再看得分 */
function better(a, b) {
    if (a.snap.targetsRemaining !== b.snap.targetsRemaining) {
        return a.snap.targetsRemaining - b.snap.targetsRemaining;
    }
    return b.snap.score - a.snap.score;
}

function searchLevel(level) {
    const angles = angleGrid();
    const powers = powerGrid();
    const settle = settleCheck(level);

    const t0 = Date.now();
    let beam = [{ sim: settle.sim, path: [], snap: settle.sim.snapshot() }];
    let best = { snap: beam[0].snap, path: [] };
    let solution = null;
    let attempts = 0;
    const perDepth = [];

    for (let depth = 1; depth <= level.shots; depth++) {
        const candidates = [];
        for (const state of beam) {
            for (const a of angles) {
                for (const p of powers) {
                    const r = tryShot(state, a, p);
                    attempts++;
                    if (better(r, best) < 0) best = { snap: r.snap, path: r.path };
                    candidates.push(r);
                }
            }
        }
        candidates.sort(better);
        const won = candidates.find(c => c.snap.won);
        perDepth.push({
            depth,
            attempts,
            bestTargetsLeft: candidates[0] ? candidates[0].snap.targetsRemaining : null,
            bestScore: candidates[0] ? candidates[0].snap.score : null,
            ms: Date.now() - t0
        });
        if (won) { solution = won; break; }
        beam = candidates.slice(0, BEAM);
    }

    return {
        level,
        settle,
        solution,
        best,
        attempts,
        perDepth,
        ms: Date.now() - t0
    };
}

// ===== 主流程 =====
function main() {
    const levels = ONLY_LEVEL
        ? [Levels.get(Number(ONLY_LEVEL))]
        : Levels.list;

    let failures = 0;
    console.log('密信·1958 关卡验证 —— 网格 %d 角度 × %d 力度，束宽 %d，最多 %s 发',
        ANGLE_N, POWER_N, BEAM, levels.map(l => l.shots).join('/'));

    for (const level of levels) {
        const problems = Levels.validate(level);
        const r = searchLevel(level);

        const title = level.title.zh;
        if (problems.length) {
            failures++;
            console.log('\n[' + title + '] ✗ 数据校验未通过：');
            problems.forEach(p => console.log('   - ' + p));
        } else {
            console.log('\n[' + title + ']');
        }
        console.log('   开局静置 ' + SETTLE + 's：最大位移 ' + r.settle.maxMove.toFixed(1) + 'px（' +
            (r.settle.maxMoveBody ? r.settle.maxMoveBody.id : '-') + '），自毁 ' +
            r.settle.selfDestroyed + ' 个，静止=' + (r.settle.quiet ? '是' : '否'));
        if (!QUIET) {
            r.perDepth.forEach(d => {
                console.log('   第 %d 发后：最优剩余目标 %d，得分 %d（累计试射 %d，%dms）',
                    d.depth, d.bestTargetsLeft, d.bestScore, d.attempts, d.ms);
            });
        }
        if (r.solution) {
            console.log('   ✓ %d 发内通关，得分 %d，星级 %d，路径：%s',
                r.solution.path.length,
                r.solution.snap.score,
                r.solution.snap.stars,
                r.solution.path.map(s => `${s.angle}°/${s.power}`).join(' → '));
        } else {
            failures++;
            console.log('   ✗ 未能找到通关路径（最优剩余目标 %d，得分 %d）',
                r.best.snap.targetsRemaining, r.best.snap.score);
        }
        if (r.settle.selfDestroyed > 0 || r.settle.maxMove > 25) {
            failures++;
            console.log('   ✗ 开局不稳定：请调整关卡布局');
        }
        console.log('   用时 %dms，试射 %d 次', r.ms, r.attempts);
    }

    console.log('\n===== 结论：%s =====', failures === 0 ? '全部关卡通过 ✓' : `${failures} 项未通过 ✗`);
    process.exit(failures === 0 ? 0 : 1);
}

main();
