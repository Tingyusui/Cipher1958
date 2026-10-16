/**
 * 《密信·1958》H5 —— 关卡模拟（无渲染、无 DOM）
 *
 * 这里是全部游戏规则所在：弹弓蓄力、发射、伤害结算、得分、胜负判定。
 * 因为完全不依赖浏览器 API，它可以在 Node 中跑自动化测试与关卡可通关性验证。
 */
(function (global) {
    'use strict';

    var NS = global.C1958 = global.C1958 || {};
    var Util = NS.Util;
    var Physics = NS.Physics;
    var Levels = NS.Levels;
    var Materials = NS.Materials;

    var FIXED_DT = 1 / 120;         // 物理固定步长
    var MAX_DRAG = 132;             // 最大拉伸距离（像素）
    var MAX_SPEED = 1280;           // 满蓄力初速度（像素/秒）
    var MIN_DRAG = 10;              // 小于此值视为取消发射
    var PROJECTILE_R = 16;
    var LEFT_SHOT_BONUS = 250;      // 每剩余一发的奖励分
    var SHOT_TIMEOUT = 8;           // 单发最长结算时间（秒）
    var LAST_SHOT_TIMEOUT = 60;     // 最后一发最长结算时间（秒）：等全场静止才判负，永远运动的物体靠它兜底
    var REST_SPEED = 26;            // 判定静止的速度阈值
    var REST_TIME = 0.5;            // 连续静止多久算结算完成

    // ===================== 模拟器 =====================
    function Simulation(level, opts) {
        opts = opts || {};
        this.events = new Util.EventBus();
        this.rng = Util.createRng(opts.seed || 19581016);
        this.level = level;
        this.world = new Physics.World({
            gravity: opts.gravity === undefined ? 1560 : opts.gravity
        });
        this.projectileProto = { r: PROJECTILE_R, mass: Materials.massOf('projectile', { shape: 'circle', r: PROJECTILE_R }) };
        this.reset();
    }

    Simulation.prototype.reset = function () {
        var level = this.level;
        var world = this.world;
        world.clear();

        this.groundY = Levels.groundYOf(level);
        this.anchor = level.slingshot || { x: 215, y: 470 };
        this.shotsLeft = level.shots;
        this.shotsUsed = 0;
        this.score = 0;
        this.blocksDestroyed = 0;
        this.targetsDestroyed = 0;
        this.totalTargets = level.bodies.filter(function (b) { return b.material === 'target'; }).length;
        this.phase = 'ready';           // ready | aiming | flying | settling | won | lost
        this.aim = { x: this.anchor.x, y: this.anchor.y, active: false };
        this.projectiles = [];
        this.acc = 0;
        this.flightTime = 0;
        this.restTime = 0;
        this.result = null;

        // 刚体登记表：即使被摧毁也从不清空，保证状态可序列化（供搜索/回放使用）
        this.registry = [];

        // 地面
        this.ground = new Physics.Body({
            id: 'ground',
            shape: 'box',
            x: Levels.WORLD.w / 2,
            y: this.groundY + 200,
            w: Levels.WORLD.w * 3,
            h: 400,
            isStatic: true,
            material: 'steel',
            restitution: 0.05,
            friction: 0.85
        });
        world.add(this.ground);
        this.registry.push(this.ground);

        // 世界边界：左右墙 + 天花板，把构件 / 投射物 / 目标都拦在摄像机范围（1280×720）内。
        // 出界回收（sweepProjectiles 等）仍然保留，作为墙没拦住的兜底。
        var walls = [
            { id: 'wall-left', x: -50, y: Levels.WORLD.h / 2 - 1000, w: 100, h: 4000 },
            { id: 'wall-right', x: Levels.WORLD.w + 50, y: Levels.WORLD.h / 2 - 1000, w: 100, h: 4000 },
            { id: 'wall-top', x: Levels.WORLD.w / 2, y: -50, w: Levels.WORLD.w * 3, h: 100 }
        ];
        walls.forEach(function (def) {
            var wall = new Physics.Body({
                id: def.id,
                shape: 'box',
                x: def.x,
                y: def.y,
                w: def.w,
                h: def.h,
                isStatic: true,
                material: 'steel',
                restitution: 0.05,
                friction: 0.85
            });
            world.add(wall);
            this.registry.push(wall);
        }, this);

        // 关卡构件
        for (var i = 0; i < level.bodies.length; i++) {
            var def = level.bodies[i];
            var mat = Materials.get(def.material);
            var shape = def.shape === 'circle'
                ? { shape: 'circle', r: def.r }
                : { shape: 'box', w: def.w, h: def.h };
            var body = new Physics.Body({
                id: def.id || (def.material + '_' + i),
                shape: def.shape,
                x: def.x,
                y: def.y,
                r: def.r || 0,
                w: def.w || 0,
                h: def.h || 0,
                mass: Materials.massOf(def.material, shape),
                restitution: mat.restitution,
                friction: mat.friction,
                material: def.material,
                data: { hp: mat.hp, maxHp: mat.hp, def: def }
            });
            world.add(body);
            this.registry.push(body);
        }

        this.events.emit('reset', this);
        return this;
    };

    // ===================== 瞄准与发射 =====================
    /** 拖动距离（像素） */
    Simulation.prototype.dragLength = function () {
        var dx = this.aim.x - this.anchor.x;
        var dy = this.aim.y - this.anchor.y;
        return Math.sqrt(dx * dx + dy * dy);
    };

    Simulation.prototype.power = function () {
        return Util.clamp(this.dragLength() / MAX_DRAG, 0, 1);
    };

    /** 当前预测的发射速度 */
    Simulation.prototype.launchVelocity = function () {
        var dx = this.anchor.x - this.aim.x;
        var dy = this.anchor.y - this.aim.y;
        var len = Math.sqrt(dx * dx + dy * dy);
        if (len < 1e-6) return { x: 0, y: 0 };
        var speed = Util.clamp(len / MAX_DRAG, 0, 1) * MAX_SPEED;
        return { x: dx / len * speed, y: dy / len * speed };
    };

    Simulation.prototype.aimAt = function (px, py) {
        if (this.phase !== 'ready' && this.phase !== 'aiming') return;
        var dx = px - this.anchor.x;
        var dy = py - this.anchor.y;
        var clamped = Util.clampLength(dx, dy, MAX_DRAG);
        this.aim.x = this.anchor.x + clamped.x;
        this.aim.y = this.anchor.y + clamped.y;
        this.aim.active = true;
        this.phase = 'aiming';
    };

    /** 以角度（度，向上为 0，逆时针为负）与力度（0~1）瞄准——供自动化测试使用 */
    Simulation.prototype.aimWithAngle = function (angleDeg, power) {
        var rad = Util.toRad(angleDeg);
        var len = Util.clamp(power, 0, 1) * MAX_DRAG;
        // 发射方向为 (cos, -sin) 的相反方向即拖动方向
        this.aim.x = this.anchor.x - Math.cos(rad) * len;
        this.aim.y = this.anchor.y + Math.sin(rad) * len;
        this.aim.active = true;
        this.phase = 'aiming';
    };

    Simulation.prototype.cancelAim = function () {
        this.aim.x = this.anchor.x;
        this.aim.y = this.anchor.y;
        this.aim.active = false;
        this.phase = 'ready';
    };

    /** 发射！返回是否成功 */
    Simulation.prototype.launch = function () {
        if (this.phase !== 'ready' && this.phase !== 'aiming') return false;
        if (this.dragLength() < MIN_DRAG) { this.cancelAim(); return false; }
        var v = this.launchVelocity();
        var body = new Physics.Body({
            id: 'projectile_' + this.shotsUsed,
            shape: 'circle',
            x: this.aim.x,
            y: this.aim.y,
            r: PROJECTILE_R,
            mass: this.projectileProto.mass,
            restitution: Materials.get('projectile').restitution,
            friction: Materials.get('projectile').friction,
            material: 'projectile',
            data: { projectile: true, hp: Infinity, maxHp: Infinity }
        });
        body.vx = v.x;
        body.vy = v.y;
        this.world.add(body);
        this.registry.push(body);
        this.projectiles.push(body);

        this.shotsUsed++;
        this.shotsLeft--;
        this.phase = 'flying';
        this.flightTime = 0;
        this.restTime = 0;
        this.events.emit('launch', { vx: v.x, vy: v.y, power: this.power(), angle: Math.atan2(-v.y, v.x) });
        return true;
    };

    // ===================== 轨迹预测 =====================
    /** 预测轨迹点（含落地/碰撞停止），返回 [{x,y}...] */
    Simulation.prototype.predictTrajectory = function (maxPoints) {
        maxPoints = maxPoints || 42;
        var v = this.launchVelocity();
        if (v.x === 0 && v.y === 0) return [];
        var pts = [];
        var x = this.aim.x, y = this.aim.y, vx = v.x, vy = v.y;
        var g = this.world.gravity;
        var h = 1 / 60;
        for (var i = 0; i < maxPoints * 3 && pts.length < maxPoints; i++) {
            vy += g * h;
            x += vx * h;
            y += vy * h;
            if (i % 3 === 0) {
                pts.push({ x: x, y: y });
                if (x < -40 || x > Levels.WORLD.w + 200 || y > Levels.WORLD.h + 100) break;
                if (this.world.overlapsPoint(x, y, PROJECTILE_R * 0.9, null)) break;
            }
        }
        return pts;
    };

    // ===================== 主循环 =====================
    Simulation.prototype.update = function (dt) {
        if (this.phase === 'won' || this.phase === 'lost') return this;
        if (dt > 0.25) dt = 0.25;
        this.acc += dt;
        var steps = 0;
        while (this.acc >= FIXED_DT && steps < 16) {
            this.fixedStep(FIXED_DT);
            this.acc -= FIXED_DT;
            steps++;
            if (this.phase === 'won' || this.phase === 'lost') break;
        }
        if (steps >= 16) this.acc = 0;
        return this;
    };

    Simulation.prototype.fixedStep = function (dt) {
        this.world.step(dt);
        this.processImpacts();
        this.sweepProjectiles(dt);
        // 胜利不等下一发：上一发的余波可能在回到 ready 后才压碎最后一个目标
        // （结构失稳是持续过程），目标清空即结算，不要求玩家再投一发。
        if (this.phase !== 'won' && this.phase !== 'lost' && this.targetsRemaining() === 0) {
            this.win();
            return;
        }
        this.checkSettled(dt);
    };

    // ===================== 伤害结算 =====================
    Simulation.prototype.processImpacts = function () {
        var impacts = this.world.impacts;
        for (var i = 0; i < impacts.length; i++) {
            var im = impacts[i];
            this.applyImpact(im.a, im.b, im.speed);
            this.applyImpact(im.b, im.a, im.speed);
            if (im.speed > 40) {
                this.events.emit('impact', {
                    speed: im.speed,
                    x: im.x,
                    y: im.y,
                    a: im.a.material,
                    b: im.b.material,
                    hasProjectile: !!(im.a.data.projectile || im.b.data.projectile)
                });
            }
        }
    };

    /** defender 受到 attacker 的撞击 */
    Simulation.prototype.applyImpact = function (defender, attacker, speed) {
        if (!defender.data || defender.data.hp === Infinity) return;
        if (attacker.isStatic) return;                 // 静态地形不造成伤害
        if (defender.removed) return;

        var dmg = Materials.damageOf(attacker.mass, defender.mass, defender.material, speed);
        if (dmg <= 0) return;
        defender.data.hp -= dmg;
        if (defender.data.hp <= 0) this.destroyBody(defender, !!attacker.data.projectile);
    };

    Simulation.prototype.destroyBody = function (body, byProjectile) {
        if (body.removed) return;
        var mat = Materials.get(body.material);
        body.data.hp = 0;
        this.world.remove(body);

        this.score += mat.score;
        if (body.material === 'target') {
            this.targetsDestroyed++;
        } else {
            this.blocksDestroyed++;
        }
        this.events.emit('destroy', {
            material: body.material,
            x: body.x,
            y: body.y,
            shape: body.shape,
            r: body.r,
            w: body.w,
            h: body.h,
            vx: body.vx,
            vy: body.vy,
            byProjectile: byProjectile,
            score: mat.score
        });
        this.events.emit('score', { score: this.score, delta: mat.score });
    };

    // ===================== 投射物与结算 =====================
    Simulation.prototype.sweepProjectiles = function (dt) {
        if (this.phase !== 'flying' && this.phase !== 'settling') return;
        this.flightTime += dt;
        for (var i = 0; i < this.projectiles.length; i++) {
            var p = this.projectiles[i];
            if (p.removed) continue;
            if (p.x < -300 || p.x > Levels.WORLD.w + 500 || p.y > Levels.WORLD.h + 500 || p.y < -2000) {
                this.world.remove(p);
                this.events.emit('projectile-gone', { reason: 'out-of-bounds' });
            }
        }
    };

    Simulation.prototype.aliveProjectiles = function () {
        return this.projectiles.filter(function (p) { return !p.removed; });
    };

    Simulation.prototype.isWorldQuiet = function (restSpeed) {
        var threshold = restSpeed === undefined ? REST_SPEED : restSpeed;
        var bodies = this.world.bodies;
        for (var i = 0; i < bodies.length; i++) {
            var b = bodies[i];
            if (b.isStatic) continue;
            if (b.speed() > threshold) return false;
        }
        return true;
    };

    Simulation.prototype.checkSettled = function (dt) {
        if (this.phase !== 'flying' && this.phase !== 'settling') return;
        this.phase = 'settling';

        var alive = this.aliveProjectiles();
        var lastShot = this.shotsLeft <= 0;
        // 最后一发的「静止」按字面来（阈值 0）：缓慢倾塌的构件速度可能长期低于 REST_SPEED，
        // 按 26 判定会把还在倒的结构误当静止、提前判负；H5 的 settle() 会把接触中
        // 速度 <3.2 的刚体精确归零，所以阈值 0 能等到真静止，不会死等兜底。
        var quiet = this.isWorldQuiet(lastShot ? 0 : REST_SPEED);
        var timeout = this.flightTime > (lastShot ? LAST_SHOT_TIMEOUT : SHOT_TIMEOUT);
        var noProjectile = alive.length === 0;

        // 最后一发不走「投射物消失即静息」捷径：余波可能还在慢慢压垮失稳的结构，
        // 等全场真正静止（或超时兜底）才结算，否则慢半拍倒下的目标会被误判成失败。
        if ((noProjectile && !lastShot) || quiet || timeout) {
            this.restTime += dt;
        } else {
            this.restTime = 0;
        }

        var restNeeded = (noProjectile && !lastShot) ? 0.25 : REST_TIME;
        if (this.restTime >= restNeeded) {
            this.endShot();
        }
    };

    Simulation.prototype.endShot = function () {
        this.projectiles.forEach(function (p) { this.world.remove(p); }, this);
        this.projectiles = [];
        this.flightTime = 0;
        this.restTime = 0;

        this.events.emit('shot-end', {
            shotsUsed: this.shotsUsed,
            shotsLeft: this.shotsLeft,
            score: this.score,
            targetsLeft: this.targetsRemaining()
        });

        var remaining = this.world.bodies.filter(function (b) {
            return b.material === 'target' && !b.removed;
        }).length;

        if (remaining === 0) {
            this.win();
        } else if (this.shotsLeft <= 0) {
            this.lose();
        } else {
            this.phase = 'ready';
            this.cancelAim();
        }
    };

    Simulation.prototype.targetsRemaining = function () {
        return this.world.bodies.filter(function (b) { return b.material === 'target'; }).length;
    };

    Simulation.prototype.win = function () {
        this.score += LEFT_SHOT_BONUS * Math.max(0, this.shotsLeft);
        this.phase = 'won';
        this.result = {
            won: true,
            score: this.score,
            stars: this.stars(),
            shotsUsed: this.shotsUsed,
            shotsLeft: this.shotsLeft,
            targetsDestroyed: this.targetsDestroyed,
            blocksDestroyed: this.blocksDestroyed
        };
        this.events.emit('win', this.result);
    };

    Simulation.prototype.lose = function () {
        this.phase = 'lost';
        this.result = {
            won: false,
            score: this.score,
            stars: 0,
            shotsUsed: this.shotsUsed,
            shotsLeft: 0,
            targetsDestroyed: this.targetsDestroyed,
            targetsLeft: this.targetsRemaining(),
            blocksDestroyed: this.blocksDestroyed
        };
        this.events.emit('lose', this.result);
    };

    Simulation.prototype.stars = function () {
        var thresholds = this.level.starScores || [0, 0, 0];
        var s = 1;
        if (this.score >= thresholds[1]) s = 2;
        if (this.score >= thresholds[2]) s = 3;
        return s;
    };

    // ===================== 自动化辅助 =====================
    /**
     * 无渲染地打一发，并推进到该发结算完成。
     * @returns {object} 结算后的快照
     */
    Simulation.prototype.autoShot = function (angleDeg, power, maxSeconds) {
        this.aimWithAngle(angleDeg, power);
        this.launch();
        var t = 0;
        var limit = maxSeconds || ((this.shotsLeft <= 0 ? LAST_SHOT_TIMEOUT : SHOT_TIMEOUT) + 2);
        while (t < limit) {
            this.update(1 / 60);
            t += 1 / 60;
            if (this.phase === 'ready' || this.phase === 'won' || this.phase === 'lost') break;
        }
        return this.snapshot();
    };

    Simulation.prototype.snapshot = function () {
        return {
            phase: this.phase,
            score: this.score,
            shotsLeft: this.shotsLeft,
            shotsUsed: this.shotsUsed,
            targetsRemaining: this.targetsRemaining(),
            targetsDestroyed: this.targetsDestroyed,
            blocksDestroyed: this.blocksDestroyed,
            won: this.phase === 'won',
            lost: this.phase === 'lost',
            stars: this.phase === 'won' ? this.stars() : 0
        };
    };

    // ===================== 状态存取（供搜索 / 回放 / 存档校验） =====================
    /**
     * 序列化可变量。刚体登记表长度固定，故可按索引还原。
     * 注意：发射的投射物会追加到登记表，因此状态里也记录了登记表长度。
     */
    Simulation.prototype.saveState = function () {
        var bodies = [];
        for (var i = 0; i < this.registry.length; i++) {
            var b = this.registry[i];
            bodies.push({
                x: b.x, y: b.y, vx: b.vx, vy: b.vy,
                hp: b.data && b.data.hp !== undefined ? b.data.hp : null,
                removed: b.removed
            });
        }
        return {
            phase: this.phase,
            score: this.score,
            shotsLeft: this.shotsLeft,
            shotsUsed: this.shotsUsed,
            targetsDestroyed: this.targetsDestroyed,
            blocksDestroyed: this.blocksDestroyed,
            acc: this.acc,
            flightTime: this.flightTime,
            restTime: this.restTime,
            bodies: bodies
        };
    };

    Simulation.prototype.loadState = function (s) {
        if (!s) throw new Error('loadState: 状态为空');
        // 状态中多出的条目必然是发射过的投射物，按顺序补齐
        var baseCount = 1 + this.level.bodies.length;
        while (this.registry.length < s.bodies.length) {
            var idx = this.registry.length - baseCount;
            var p = new Physics.Body({
                id: 'projectile_' + idx,
                shape: 'circle',
                x: this.anchor.x,
                y: this.anchor.y,
                r: PROJECTILE_R,
                mass: this.projectileProto.mass,
                restitution: Materials.get('projectile').restitution,
                friction: Materials.get('projectile').friction,
                material: 'projectile',
                data: { projectile: true, hp: Infinity, maxHp: Infinity }
            });
            this.world.add(p);
            this.registry.push(p);
        }
        if (s.bodies.length < baseCount) throw new Error('loadState: 状态与关卡不匹配');
        for (var i = 0; i < this.registry.length; i++) {
            var b = this.registry[i];
            var st = s.bodies[i];
            b.x = st.x; b.y = st.y; b.vx = st.vx; b.vy = st.vy;
            b.removed = st.removed;
            if (b.data && st.hp !== null) b.data.hp = st.hp;
            b.contacts = 0;
            b.impactSpeed = 0;
        }
        this.world.bodies = this.registry.filter(function (b) { return !b.removed; });
        this.world.contacts.length = 0;
        this.world.impacts.length = 0;

        this.phase = s.phase;
        this.score = s.score;
        this.shotsLeft = s.shotsLeft;
        this.shotsUsed = s.shotsUsed;
        this.targetsDestroyed = s.targetsDestroyed;
        this.blocksDestroyed = s.blocksDestroyed;
        this.acc = s.acc;
        this.flightTime = s.flightTime;
        this.restTime = s.restTime;
        this.projectiles = this.registry.filter(function (b) { return b.data && b.data.projectile && !b.removed; });
        this.aim.x = this.anchor.x;
        this.aim.y = this.anchor.y;
        this.aim.active = false;
        return this;
    };

    /** 复制出一个等价模拟器（用于搜索分支） */
    Simulation.prototype.clone = function () {
        var copy = new NS.Simulation(this.level, { seed: 1, gravity: this.world.gravity });
        copy.loadState(this.saveState());
        return copy;
    };

    NS.Simulation = Simulation;
    NS.SimConst = {
        FIXED_DT: FIXED_DT,
        MAX_DRAG: MAX_DRAG,
        MAX_SPEED: MAX_SPEED,
        PROJECTILE_R: PROJECTILE_R,
        LEFT_SHOT_BONUS: LEFT_SHOT_BONUS
    };
})(typeof globalThis !== 'undefined' ? globalThis : this);
