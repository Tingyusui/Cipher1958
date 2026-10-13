/**
 * 《密信·1958》H5 —— 关卡控制器
 *
 * 职责：把「模拟（Simulation）」「渲染（Renderer）」「特效（Particles）」「音频（Audio）」
 * 粘在一起，并处理指针 / 触摸 / 键盘输入与主循环。
 * 胜负与菜单流程通过事件抛给 UI 层，控制器本身不认识 DOM 菜单。
 */
(function (global) {
    'use strict';

    var NS = global.C1958 = global.C1958 || {};
    var Util = NS.Util;

    var GRAB_RADIUS = 300;      // 在弹弓附近多大范围内可以开始拖拽

    function GameController(canvas, opts) {
        opts = opts || {};
        this.canvas = canvas;
        this.events = new Util.EventBus();
        this.renderer = new NS.Renderer(canvas);
        this.particles = new NS.Particles.System({ quality: opts.quality || 'medium' });
        this.sim = null;
        this.level = null;
        this.running = false;
        this.paused = false;
        this.blocked = false;           // 剧情/结算浮层打开时禁止输入
        this.dragging = false;
        this.pointerId = null;
        this.lastTs = 0;
        this.rafId = null;
        this._soundBudget = 0;
        this._soundTimer = 0;
        this._onResize = this.renderer.resize.bind(this.renderer);

        this.bindInput();
        global.addEventListener('resize', this._onResize);
    }

    GameController.prototype.setQuality = function (q) {
        this.renderer.setQuality(q);
        this.particles.setQuality(q);
        this.renderer.resize();
    };

    // ===================== 关卡装载 =====================
    GameController.prototype.loadLevel = function (level) {
        this.level = level;
        this.sim = new NS.Simulation(level, { seed: 19581016 });
        this.particles.clear();
        this.dragging = false;
        this.paused = false;
        this.blocked = false;
        this.wireSimEvents();
        this.events.emit('level-loaded', { level: level, sim: this.sim });
        return this.sim;
    };

    GameController.prototype.wireSimEvents = function () {
        var self = this;
        var sim = this.sim;

        sim.events.on('launch', function (e) {
            NS.Audio.play('launch');
            self.particles.dust(sim.aim.x, sim.aim.y, 0.35);
            self.events.emit('launch', e);
        });

        sim.events.on('impact', function (e) {
            if (e.speed < 90) return;
            var strength = Math.min(1, e.speed / 900);
            if (self._soundBudget > 0) {
                NS.Audio.play('impact', { strength: strength });
                self._soundBudget--;
            }
            self.particles.dust(e.x, e.y, strength * 0.8);
            if (strength > 0.55) self.renderer.shakeScreen(strength * 7);
        });

        sim.events.on('destroy', function (e) {
            var size = e.shape === 'circle' ? e.r * 1.6 : Math.max(e.w, e.h) * 0.5;
            self.particles.debris(e.material, e.x, e.y, size);
            if (e.material === 'target') {
                NS.Audio.play('target');
                self.particles.scoreText(e.x, e.y - 10, '+' + e.score, '#8d2f26');
                self.renderer.shakeScreen(9);
            } else {
                NS.Audio.play(e.material === 'glass' ? 'break-glass'
                    : (e.material === 'stone' ? 'break-stone' : 'break-wood'));
                self.particles.scoreText(e.x, e.y - 6, '+' + e.score, '#5d4037');
                self.renderer.shakeScreen(5);
            }
            self.events.emit('destroy', e);
        });

        sim.events.on('score', function (e) {
            self.events.emit('score', e);
        });

        sim.events.on('shot-end', function (e) {
            self.events.emit('shot-end', e);
        });

        sim.events.on('win', function (r) {
            NS.Audio.play('win');
            self.events.emit('win', r);
        });

        sim.events.on('lose', function (r) {
            NS.Audio.play('lose');
            self.events.emit('lose', r);
        });
    };

    // ===================== 输入 =====================
    GameController.prototype.bindInput = function () {
        var self = this;
        var canvas = this.canvas;

        var canAim = function () {
            return self.sim && !self.paused && !self.blocked &&
                (self.sim.phase === 'ready' || self.sim.phase === 'aiming');
        };

        var toWorld = function (evt) {
            return self.renderer.screenToWorld(evt.clientX, evt.clientY);
        };

        var down = function (evt) {
            if (!canAim()) return;
            var p = toWorld(evt);
            var d = Util.dist(p.x, p.y, self.sim.anchor.x, self.sim.anchor.y);
            if (d > GRAB_RADIUS) return;
            self.dragging = true;
            self.pointerId = evt.pointerId === undefined ? null : evt.pointerId;
            if (canvas.setPointerCapture && evt.pointerId !== undefined) {
                try { canvas.setPointerCapture(evt.pointerId); } catch (e) { /* ignore */ }
            }
            self.sim.aimAt(p.x, p.y);
            NS.Audio.play('stretch');
            evt.preventDefault();
        };

        var move = function (evt) {
            if (!self.dragging || !canAim()) return;
            var p = toWorld(evt);
            self.sim.aimAt(p.x, p.y);
            evt.preventDefault();
        };

        var up = function (evt) {
            if (!self.dragging) return;
            self.dragging = false;
            if (self.sim && (self.sim.phase === 'aiming' || self.sim.phase === 'ready')) {
                self.sim.launch();
            }
            if (evt && evt.preventDefault) evt.preventDefault();
        };

        canvas.addEventListener('pointerdown', down);
        global.addEventListener('pointermove', move);
        global.addEventListener('pointerup', up);
        global.addEventListener('pointercancel', up);
        // 兜底：老浏览器
        if (!global.PointerEvent) {
            canvas.addEventListener('mousedown', down);
            global.addEventListener('mousemove', move);
            global.addEventListener('mouseup', up);
            canvas.addEventListener('touchstart', function (e) { down(e.touches[0]); }, { passive: false });
            global.addEventListener('touchmove', function (e) { move(e.touches[0]); }, { passive: false });
            global.addEventListener('touchend', up);
        }

        global.addEventListener('keydown', function (e) {
            if (!self.sim) return;
            if (e.key === 'Escape' || e.key === 'p' || e.key === 'P') {
                self.events.emit('request-pause');
            } else if (e.key === 'r' || e.key === 'R') {
                self.events.emit('request-restart');
            }
        });

        global.document.addEventListener('visibilitychange', function () {
            if (global.document.hidden && self.running && !self.paused && !self.blocked) {
                self.events.emit('request-pause');
            }
        });
    };

    // ===================== 主循环 =====================
    GameController.prototype.start = function () {
        if (this.running) return;
        this.running = true;
        this.lastTs = 0;
        var self = this;
        var frame = function (ts) {
            if (!self.running) return;
            self.rafId = global.requestAnimationFrame(frame);
            self.tick(ts);
        };
        this.rafId = global.requestAnimationFrame(frame);
    };

    GameController.prototype.stop = function () {
        this.running = false;
        if (this.rafId) global.cancelAnimationFrame(this.rafId);
        this.rafId = null;
    };

    GameController.prototype.tick = function (ts) {
        var dt = this.lastTs ? (ts - this.lastTs) / 1000 : 1 / 60;
        this.lastTs = ts;
        if (dt > 0.06) dt = 0.06;       // 切后台回来不要跳帧

        // 音效预算：每 1/8 秒最多 3 个撞击音
        this._soundTimer += dt;
        if (this._soundTimer > 0.125) {
            this._soundTimer = 0;
            this._soundBudget = 3;
        }

        if (this.sim && !this.paused) {
            this.sim.update(dt);
            this.particles.update(dt);
        }

        if (this.sim) {
            var aiming = this.dragging && (this.sim.phase === 'aiming' || this.sim.phase === 'ready');
            this.renderer.render(this.sim, this.particles, {
                aiming: aiming,
                trajectory: aiming ? this.sim.predictTrajectory(30) : null
            });
        }
    };

    GameController.prototype.setBlocked = function (blocked) {
        this.blocked = !!blocked;
        if (blocked) this.dragging = false;
    };

    GameController.prototype.pause = function () {
        this.paused = true;
        this.dragging = false;
    };

    GameController.prototype.resume = function () {
        this.paused = false;
        this.lastTs = 0;
    };

    GameController.prototype.restart = function () {
        if (!this.level) return;
        var level = this.level;
        this.loadLevel(level);
        this.resume();
        this.events.emit('restarted', { level: level });
    };

    NS.GameController = GameController;
})(typeof globalThis !== 'undefined' ? globalThis : this);
