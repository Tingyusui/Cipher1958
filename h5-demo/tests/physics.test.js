/**
 * 物理引擎单元测试
 *   node --test tests/
 */
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { loadGame } = require('../tools/lib/load-game');

const NS = loadGame();
const { Physics, Materials } = NS;

function circle(x, y, r, opts) {
    return new Physics.Body(Object.assign({ shape: 'circle', x, y, r, mass: 1 }, opts));
}
function box(x, y, w, h, opts) {
    return new Physics.Body(Object.assign({ shape: 'box', x, y, w, h, mass: 1 }, opts));
}
function ground(groundY) {
    return new Physics.Body({
        shape: 'box', x: 640, y: groundY + 200, w: 3840, h: 400,
        isStatic: true, restitution: 0.05, friction: 0.85
    });
}

test('圆-圆碰撞：法向由 A 指向 B，深度正确', () => {
    const m = Physics.collide(circle(0, 0, 10), circle(15, 0, 10));
    assert.ok(m, '应当发生碰撞');
    assert.equal(m.nx, 1);
    assert.equal(m.ny, 0);
    assert.ok(Math.abs(m.depth - 5) < 1e-9);
});

test('圆-圆碰撞：分离时返回 null', () => {
    assert.equal(Physics.collide(circle(0, 0, 10), circle(30, 0, 10)), null);
});

test('矩形-矩形碰撞：取最小穿透轴', () => {
    const a = box(0, 0, 20, 20);
    const b = box(12, 2, 20, 20);
    const m = Physics.collide(a, b);
    assert.equal(m.nx, 1);
    assert.equal(m.ny, 0);
    assert.ok(Math.abs(m.depth - 8) < 1e-9);
});

test('圆-矩形碰撞：外侧接触与圆心陷入都可用', () => {
    const c = circle(0, 0, 6);
    const b = box(10, 0, 20, 20);      // 左边界 x=0
    const m = Physics.collide(c, b);
    assert.ok(m);
    assert.equal(m.nx, 1);             // 由圆指向矩形
    assert.ok(Math.abs(m.depth - 6) < 1e-9);

    const inside = Physics.collide(circle(2, 0, 3), box(10, 0, 20, 20));
    assert.ok(inside, '圆心在矩形内部也必须产生接触');
    assert.ok(inside.depth > 0);
});

test('重力与静止：小球落到地面后停在地面之上', () => {
    const world = new Physics.World({ gravity: 1560 });
    world.add(ground(620));
    const ball = circle(400, 100, 16, { restitution: 0.2, friction: 0.5, mass: 6 });
    world.add(ball);
    for (let i = 0; i < 360; i++) world.step(1 / 120);

    assert.ok(ball.y < 620, '小球不应穿透地面');
    assert.ok(Math.abs(ball.y - (620 - 16)) < 3, `静止位置应贴近地面，实际 ${ball.y}`);
    assert.ok(Math.abs(ball.vy) < 5, '静止后竖直速度应接近 0');
});

test('弹性：高速撞击后会发生反弹', () => {
    const world = new Physics.World({ gravity: 0 });
    world.add(box(640, 700, 3840, 100, { isStatic: true, restitution: 0.8 }));
    const ball = circle(640, 400, 12, { restitution: 0.8, mass: 1 });
    ball.vy = 900;
    world.add(ball);
    let bounced = false;
    for (let i = 0; i < 120 && !bounced; i++) {
        world.step(1 / 120);
        if (ball.vy < -200) bounced = true;
    }
    assert.ok(bounced, '撞击后应出现向上的速度');
});

test('堆叠稳定：木箱落在静止平台上 3 秒内不下沉、不抖动', () => {
    const world = new Physics.World({ gravity: 1560 });
    world.add(ground(620));
    const crate = box(500, 300, 40, 90, {
        mass: Materials.massOf('wood', { shape: 'box', w: 40, h: 90 }),
        restitution: 0.16, friction: 0.62
    });
    world.add(crate);
    for (let i = 0; i < 360; i++) world.step(1 / 120);

    const bottom = crate.y + crate.hh;
    assert.ok(Math.abs(bottom - 620) < 3, `箱底应贴合地面，实际 ${bottom.toFixed(2)}`);
    assert.ok(crate.speed() < 6, `静止后速度应接近 0，实际 ${crate.speed().toFixed(2)}`);
});

test('宽相：静态-静态组合被跳过，动态-静态组合被保留', () => {
    const world = new Physics.World();
    world.add(box(0, 0, 10, 10, { isStatic: true }));
    world.add(box(5, 0, 10, 10, { isStatic: true }));
    const dynamic = box(3, 0, 10, 10);
    world.add(dynamic);
    const pairs = world.broadphase();
    assert.equal(pairs.length, 2, '两个静态体之间不应生成碰撞对');
});

test('撞击事件：记录法向相对速度', () => {
    const world = new Physics.World({ gravity: 1560 });
    world.add(ground(620));
    const ball = circle(300, 300, 14, { mass: 5 });
    ball.vy = 700;
    world.add(ball);
    let maxSpeed = 0;
    for (let i = 0; i < 200; i++) {
        world.step(1 / 120);
        world.impacts.forEach(im => { maxSpeed = Math.max(maxSpeed, im.speed); });
    }
    assert.ok(maxSpeed > 500, `应记录到高速撞击，实际 ${maxSpeed.toFixed(1)}`);
});

test('材质：质量与伤害公式单调合理', () => {
    const glass = { shape: 'box', w: 30, h: 120 };
    const wood = { shape: 'box', w: 40, h: 130 };
    const steel = { shape: 'box', w: 34, h: 220 };
    assert.ok(Materials.massOf('glass', glass) < Materials.massOf('wood', wood));
    assert.ok(Materials.massOf('wood', wood) < Materials.massOf('steel', steel));

    const mGlass = Materials.massOf('glass', glass);
    const mProj = Materials.massOf('projectile', { shape: 'circle', r: 16 });
    const slow = Materials.damageOf(mProj, mGlass, 'glass', 80);
    const fast = Materials.damageOf(mProj, mGlass, 'glass', 900);
    assert.equal(slow, 0, '低于阈值的撞击不应造成伤害');
    assert.ok(fast > Materials.get('glass').hp, '全速命中应足以击碎玻璃');
    assert.ok(fast > slow);
    assert.equal(Materials.damageOf(mProj, 5, 'steel', 2000), 0, '钢材不应被摧毁');
});
