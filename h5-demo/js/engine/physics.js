/**
 * 《密信·1958》H5 —— 轻量 2D 物理引擎
 *
 * 特性：
 *  - 圆形与轴对齐矩形（AABB）刚体，无旋转（以「破坏判定」表现坍塌）
 *  - 顺序冲量求解：法向冲量 + 库仑摩擦 + 位置修正（Baumgarte + slop）
 *  - 静止体（static）与动态体混用，支持质量比悬殊的撞击
 *  - 每步产出 impact 事件（供伤害计算、音效与粒子使用），引擎本身不含游戏规则
 *
 * 单位：像素 / 秒。重力为正表示向下。
 */
(function (global) {
    'use strict';

    var NS = global.C1958 = global.C1958 || {};
    var EPS = 1e-6;

    // ===================== 刚体 =====================
    function Body(opts) {
        opts = opts || {};
        this.id = opts.id || ('b' + (Body._seq = (Body._seq || 0) + 1));
        this.shape = opts.shape || 'box';   // 'circle' | 'box'
        this.x = opts.x || 0;
        this.y = opts.y || 0;
        this.vx = opts.vx || 0;
        this.vy = opts.vy || 0;

        // 圆形
        this.r = opts.r || 0;
        // 矩形
        this.w = opts.w || 0;
        this.h = opts.h || 0;
        this.hw = this.w / 2;
        this.hh = this.h / 2;

        this.mass = opts.mass || 1;
        this.isStatic = !!opts.isStatic;
        this.invMass = this.isStatic ? 0 : 1 / this.mass;
        this.restitution = opts.restitution === undefined ? 0.15 : opts.restitution;
        this.friction = opts.friction === undefined ? 0.5 : opts.friction;
        this.material = opts.material || 'wood';
        this.data = opts.data || {};
        this.removed = false;

        this.contacts = 0;
        this.impactSpeed = 0;   // 本步内受到的最大法向撞击速度
    }

    Body.prototype.minX = function () { return this.shape === 'circle' ? this.x - this.r : this.x - this.hw; };
    Body.prototype.maxX = function () { return this.shape === 'circle' ? this.x + this.r : this.x + this.hw; };
    Body.prototype.minY = function () { return this.shape === 'circle' ? this.y - this.r : this.y - this.hh; };
    Body.prototype.maxY = function () { return this.shape === 'circle' ? this.y + this.r : this.y + this.hh; };

    Body.prototype.speed = function () { return Math.sqrt(this.vx * this.vx + this.vy * this.vy); };

    Body.prototype.applyImpulse = function (ix, iy) {
        if (this.isStatic) return;
        this.vx += ix * this.invMass;
        this.vy += iy * this.invMass;
    };

    /** 是否包含某点（可附加半径） */
    Body.prototype.containsPoint = function (px, py, pad) {
        pad = pad || 0;
        if (this.shape === 'circle') {
            var dx = px - this.x, dy = py - this.y;
            var rr = this.r + pad;
            return dx * dx + dy * dy <= rr * rr;
        }
        return px >= this.x - this.hw - pad && px <= this.x + this.hw + pad &&
               py >= this.y - this.hh - pad && py <= this.y + this.hh + pad;
    };

    // ===================== 碰撞检测 =====================
    // 约定：返回的 (nx, ny) 为由 A 指向 B 的单位法向，depth 为穿透深度。

    function collideCircleCircle(a, b) {
        var dx = b.x - a.x, dy = b.y - a.y;
        var rsum = a.r + b.r;
        var d2 = dx * dx + dy * dy;
        if (d2 > rsum * rsum) return null;
        var d = Math.sqrt(d2);
        if (d < EPS) return { nx: 0, ny: -1, depth: rsum };
        return { nx: dx / d, ny: dy / d, depth: rsum - d };
    }

    function collideBoxBox(a, b) {
        var dx = b.x - a.x, dy = b.y - a.y;
        var ox = (a.hw + b.hw) - Math.abs(dx);
        if (ox <= 0) return null;
        var oy = (a.hh + b.hh) - Math.abs(dy);
        if (oy <= 0) return null;
        if (ox < oy) return { nx: dx < 0 ? -1 : 1, ny: 0, depth: ox };
        return { nx: 0, ny: dy < 0 ? -1 : 1, depth: oy };
    }

    /** 由 圆 -> 矩形 的法向 */
    function collideCircleBoxRaw(circle, box) {
        var cx = Math.max(box.x - box.hw, Math.min(circle.x, box.x + box.hw));
        var cy = Math.max(box.y - box.hh, Math.min(circle.y, box.y + box.hh));
        var dx = circle.x - cx, dy = circle.y - cy;
        var d2 = dx * dx + dy * dy;
        if (d2 > EPS) {
            if (d2 > circle.r * circle.r) return null;
            var d = Math.sqrt(d2);
            return { nx: -dx / d, ny: -dy / d, depth: circle.r - d };
        }
        // 圆心落在矩形内部：沿最小穿透轴推出
        var left = circle.x - (box.x - box.hw);
        var right = (box.x + box.hw) - circle.x;
        var top = circle.y - (box.y - box.hh);
        var bottom = (box.y + box.hh) - circle.y;
        var m = Math.min(left, right, top, bottom);
        if (m === left) return { nx: 1, ny: 0, depth: circle.r + left };
        if (m === right) return { nx: -1, ny: 0, depth: circle.r + right };
        if (m === top) return { nx: 0, ny: 1, depth: circle.r + top };
        return { nx: 0, ny: -1, depth: circle.r + bottom };
    }

    function collide(a, b) {
        if (a.shape === 'circle' && b.shape === 'circle') return collideCircleCircle(a, b);
        if (a.shape === 'box' && b.shape === 'box') return collideBoxBox(a, b);
        if (a.shape === 'circle') return collideCircleBoxRaw(a, b);
        var m = collideCircleBoxRaw(b, a);
        if (!m) return null;
        return { nx: -m.nx, ny: -m.ny, depth: m.depth };
    }

    // ===================== 物理世界 =====================
    function World(opts) {
        opts = opts || {};
        this.gravity = opts.gravity === undefined ? 1560 : opts.gravity;
        this.iterations = opts.iterations || 8;
        this.slop = opts.slop === undefined ? 0.35 : opts.slop;
        this.correction = opts.correction === undefined ? 0.7 : opts.correction;
        this.restitutionThreshold = opts.restitutionThreshold === undefined ? 70 : opts.restitutionThreshold;
        this.bodies = [];
        this.contacts = [];
        /** 本步产生的撞击事件：{ a, b, speed, x, y } */
        this.impacts = [];
        /** 本步被销毁的刚体（由上层在 step 后处理） */
        this.stats = { pairs: 0, solved: 0 };
    }

    World.prototype.add = function (body) {
        this.bodies.push(body);
        return body;
    };

    World.prototype.remove = function (body) {
        body.removed = true;
        return this;
    };

    World.prototype.clear = function () {
        this.bodies.length = 0;
        this.contacts.length = 0;
        this.impacts.length = 0;
    };

    World.prototype.sweep = function () {
        if (!this.bodies.some(function (b) { return b.removed; })) return;
        this.bodies = this.bodies.filter(function (b) { return !b.removed; });
    };

    /** 宽相：X 轴排序扫描，返回候选对 */
    World.prototype.broadphase = function () {
        var list = this.bodies.slice().sort(function (a, b) { return a.minX() - b.minX(); });
        var pairs = [];
        for (var i = 0; i < list.length; i++) {
            var a = list[i];
            for (var j = i + 1; j < list.length; j++) {
                var b = list[j];
                if (b.minX() > a.maxX()) break;
                if (a.isStatic && b.isStatic) continue;
                if (a.minY() > b.maxY() || b.minY() > a.maxY()) continue;
                pairs.push([a, b]);
            }
        }
        return pairs;
    };

    /** 窄相：生成接触点 */
    World.prototype.detect = function () {
        var pairs = this.broadphase();
        var contacts = this.contacts;
        contacts.length = 0;
        for (var i = 0; i < pairs.length; i++) {
            var a = pairs[i][0], b = pairs[i][1];
            var m = collide(a, b);
            if (!m) continue;
            // 沿法向的相对速度（由 A 指向 B 为正表示分离）
            var rvx = b.vx - a.vx, rvy = b.vy - a.vy;
            var vn = rvx * m.nx + rvy * m.ny;
            contacts.push({
                a: a, b: b,
                nx: m.nx, ny: m.ny,
                depth: m.depth,
                impact: vn < 0 ? -vn : 0,
                restitution: Math.min(a.restitution, b.restitution),
                friction: Math.sqrt(a.friction * b.friction)
            });
        }
        this.stats.pairs = pairs.length;
        this.stats.solved = contacts.length;
        return contacts;
    };

    /** 速度求解 + 位置修正 */
    World.prototype.solve = function () {
        var contacts = this.contacts;
        var iterations = this.iterations;

        for (var it = 0; it < iterations; it++) {
            for (var i = 0; i < contacts.length; i++) {
                var c = contacts[i];
                var a = c.a, b = c.b;
                var invSum = a.invMass + b.invMass;
                if (invSum === 0) continue;

                var rvx = b.vx - a.vx, rvy = b.vy - a.vy;
                var vn = rvx * c.nx + rvy * c.ny;
                if (vn > 0) continue;   // 正在分离

                // 低速接触不反弹，避免抖动
                var e = c.impact > this.restitutionThreshold ? c.restitution : 0;
                var jn = -(1 + e) * vn / invSum;
                if (jn < 0) jn = 0;

                a.vx -= jn * c.nx * a.invMass;
                a.vy -= jn * c.ny * a.invMass;
                b.vx += jn * c.nx * b.invMass;
                b.vy += jn * c.ny * b.invMass;

                // 摩擦
                rvx = b.vx - a.vx; rvy = b.vy - a.vy;
                var tx = rvx - (rvx * c.nx + rvy * c.ny) * c.nx;
                var ty = rvy - (rvx * c.nx + rvy * c.ny) * c.ny;
                var tlen = Math.sqrt(tx * tx + ty * ty);
                if (tlen > EPS) {
                    tx /= tlen; ty /= tlen;
                    var jt = -(rvx * tx + rvy * ty) / invSum;
                    var maxF = c.friction * jn;
                    jt = Math.max(-maxF, Math.min(maxF, jt));
                    a.vx -= jt * tx * a.invMass;
                    a.vy -= jt * ty * a.invMass;
                    b.vx += jt * tx * b.invMass;
                    b.vy += jt * ty * b.invMass;
                }
            }
        }

        // 位置修正：消除穿透，保留 slop 以稳定堆叠
        for (var k = 0; k < contacts.length; k++) {
            var cc = contacts[k];
            var invSum2 = cc.a.invMass + cc.b.invMass;
            if (invSum2 === 0) continue;
            var pen = cc.depth - this.slop;
            if (pen <= 0) continue;
            var corr = pen / invSum2 * this.correction;
            cc.a.x -= corr * cc.nx * cc.a.invMass;
            cc.a.y -= corr * cc.ny * cc.a.invMass;
            cc.b.x += corr * cc.nx * cc.b.invMass;
            cc.b.y += corr * cc.ny * cc.b.invMass;
        }

        // 记录撞击事件与接触计数
        var impacts = this.impacts;
        impacts.length = 0;
        for (var m = 0; m < contacts.length; m++) {
            var ct = contacts[m];
            ct.a.contacts++; ct.b.contacts++;
            if (ct.impact > 0) {
                if (ct.impact > ct.a.impactSpeed) ct.a.impactSpeed = ct.impact;
                if (ct.impact > ct.b.impactSpeed) ct.b.impactSpeed = ct.impact;
                impacts.push({
                    a: ct.a, b: ct.b,
                    speed: ct.impact,
                    x: (ct.a.x + ct.b.x) / 2,
                    y: (ct.a.y + ct.b.y) / 2,
                    nx: ct.nx, ny: ct.ny
                });
            }
        }
    };

    /** 静息阻尼：让堆叠体尽快稳定下来，避免永久抖动 */
    World.prototype.settle = function () {
        for (var i = 0; i < this.bodies.length; i++) {
            var b = this.bodies[i];
            if (b.isStatic) continue;
            if (b.contacts > 0) {
                var sp = b.speed();
                if (sp < 26) {
                    b.vx *= 0.55;
                    b.vy *= 0.55;
                }
                if (sp < 3.2) { b.vx = 0; b.vy = 0; }
            }
        }
    };

    /**
     * 推进一个固定步长。
     * @param {number} dt 秒
     */
    World.prototype.step = function (dt) {
        var bodies = this.bodies, i, b;

        // 重置每步统计
        for (i = 0; i < bodies.length; i++) {
            bodies[i].contacts = 0;
            bodies[i].impactSpeed = 0;
        }

        // 1. 积分速度
        for (i = 0; i < bodies.length; i++) {
            b = bodies[i];
            if (b.isStatic) continue;
            b.vy += this.gravity * dt;
        }

        // 2. 积分位置
        for (i = 0; i < bodies.length; i++) {
            b = bodies[i];
            if (b.isStatic) continue;
            b.x += b.vx * dt;
            b.y += b.vy * dt;
        }

        // 3. 碰撞检测与求解
        this.detect();
        this.solve();
        this.settle();

        // 4. 清理被移除的刚体
        this.sweep();
        return this;
    };

    /** 判断某点（含半径）是否与任何刚体重叠 —— 用于轨迹预测 */
    World.prototype.overlapsPoint = function (px, py, pad, ignore) {
        for (var i = 0; i < this.bodies.length; i++) {
            var b = this.bodies[i];
            if (b === ignore || b.removed) continue;
            if (b.containsPoint(px, py, pad)) return b;
        }
        return null;
    };

    /** 找出一段线段上最先命中的刚体（简单等距采样） */
    World.prototype.sampleHit = function (x0, y0, x1, y1, pad, ignore, steps) {
        steps = steps || 24;
        for (var s = 1; s <= steps; s++) {
            var t = s / steps;
            var x = x0 + (x1 - x0) * t;
            var y = y0 + (y1 - y0) * t;
            var hit = this.overlapsPoint(x, y, pad, ignore);
            if (hit) return { body: hit, x: x, y: y, t: t };
        }
        return null;
    };

    NS.Physics = {
        Body: Body,
        World: World,
        collide: collide,
        EPS: EPS
    };
})(typeof globalThis !== 'undefined' ? globalThis : this);
