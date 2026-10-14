/**
 * 《密信·1958》H5 —— Canvas 渲染器
 *
 * 逻辑分辨率固定 1280×720，按容器等比缩放（含 HiDPI 支持）。
 * 所有美术均由代码绘制：渐变天空、剪影远景、纸张质感、构件纹理与破损裂纹。
 * 静态背景按主题缓存到离屏画布，避免每帧重绘。
 */
(function (global) {
    'use strict';

    var NS = global.C1958 = global.C1958 || {};
    var Util = NS.Util;

    var W = 1280, H = 720;

    // ===== 主题配色 =====
    var THEMES = {
        gobi: {
            sky: ['#f4dfae', '#eec97f', '#e0ae62'],
            sun: 'rgba(255,236,190,0.95)',
            far: '#c9a06a', mid: '#b58753', near: '#9d7043',
            ground: ['#c79a5f', '#a97c44'],
            haze: 'rgba(244,223,174,0.55)'
        },
        campus: {
            sky: ['#cfe0ea', '#a9c4d6', '#8fadc2'],
            sun: 'rgba(255,255,240,0.7)',
            far: '#7d94a5', mid: '#6b8294', near: '#556b7c',
            ground: ['#b9b09a', '#968c76'],
            haze: 'rgba(207,224,234,0.5)'
        },
        lab: {
            sky: ['#4a4f57', '#3b4048', '#2c3037'],
            sun: 'rgba(255,230,170,0.28)',
            far: '#3a4048', mid: '#31363d', near: '#272b31',
            ground: ['#5c5f63', '#42454a'],
            haze: 'rgba(120,130,145,0.25)'
        },
        nuclear: {
            sky: ['#e7c79a', '#c98f63', '#8f5b45'],
            sun: 'rgba(255,214,150,0.9)',
            far: '#8a6552', mid: '#6f4e40', near: '#543a30',
            ground: ['#b08355', '#8c6640'],
            haze: 'rgba(231,199,154,0.45)'
        },
        sunrise: {
            sky: ['#f6d08a', '#e8a05f', '#b9633f'],
            sun: 'rgba(255,244,214,0.98)',
            far: '#8f5a45', mid: '#734437', near: '#552f28',
            ground: ['#c08a55', '#8f6039'],
            haze: 'rgba(246,208,138,0.42)'
        }
    };

    function hash(str) {
        var h = 2166136261;
        for (var i = 0; i < str.length; i++) {
            h ^= str.charCodeAt(i);
            h = Math.imul(h, 16777619);
        }
        return h >>> 0;
    }

    function roundRect(ctx, x, y, w, h, r) {
        r = Math.min(r, Math.abs(w) / 2, Math.abs(h) / 2);
        ctx.beginPath();
        ctx.moveTo(x + r, y);
        ctx.lineTo(x + w - r, y);
        ctx.quadraticCurveTo(x + w, y, x + w, y + r);
        ctx.lineTo(x + w, y + h - r);
        ctx.quadraticCurveTo(x + w, y + h, x + w - r, y + h);
        ctx.lineTo(x + r, y + h);
        ctx.quadraticCurveTo(x, y + h, x, y + h - r);
        ctx.lineTo(x, y + r);
        ctx.quadraticCurveTo(x, y, x + r, y);
        ctx.closePath();
    }

    // ===================== 渲染器 =====================
    function Renderer(canvas) {
        this.canvas = canvas;
        this.ctx = canvas.getContext('2d');
        this.width = W;
        this.height = H;
        this.dpr = 1;
        this.quality = 'medium';
        this.bgCache = {};
        this.paperPattern = null;
        this.time = 0;
        this.shake = { mag: 0, t: 0 };
        this.resize();
        this.buildPaperPattern();
    }

    Renderer.prototype.setQuality = function (q) {
        this.quality = q;
    };

    /**
     * Canvas 文字要用的字体栈。字体栈只在 css/style.css 定义一次，
     * 这里交给 NS.Util.canvasFont 运行时读取，换字体不需要改 JS。
     */
    Renderer.prototype.resolveFont = function () {
        if (!this._font) this._font = NS.Util.canvasFont(this.canvas);
        return this._font;
    };

    Renderer.prototype.resize = function () {
        var rect = this.canvas.getBoundingClientRect();
        var dpr = Math.min(global.devicePixelRatio || 1, this.quality === 'low' ? 1 : 2);
        this.dpr = dpr;
        var cssW = Math.max(1, Math.round(rect.width || W));
        var cssH = Math.max(1, Math.round(rect.height || H));
        this.canvas.width = Math.round(cssW * dpr);
        this.canvas.height = Math.round(cssH * dpr);
        this.cssWidth = cssW;
        this.cssHeight = cssH;
        // 等比缩放并居中（letterbox）
        this.viewScale = Math.min(cssW / W, cssH / H);
        this.viewX = (cssW - W * this.viewScale) / 2;
        this.viewY = (cssH - H * this.viewScale) / 2;
    };

    Renderer.prototype.screenToWorld = function (clientX, clientY) {
        var rect = this.canvas.getBoundingClientRect();
        var x = clientX - rect.left;
        var y = clientY - rect.top;
        return {
            x: (x - this.viewX) / this.viewScale,
            y: (y - this.viewY) / this.viewScale
        };
    };

    Renderer.prototype.buildPaperPattern = function () {
        var size = 128;
        var c = global.document.createElement('canvas');
        c.width = c.height = size;
        var g = c.getContext('2d');
        g.fillStyle = '#f5e6d3';
        g.fillRect(0, 0, size, size);
        var rng = Util.createRng(1958);
        for (var i = 0; i < 900; i++) {
            var x = rng() * size, y = rng() * size;
            g.fillStyle = 'rgba(120,90,60,' + (0.015 + rng() * 0.03).toFixed(3) + ')';
            g.fillRect(x, y, 1 + rng() * 1.6, 1 + rng() * 1.6);
        }
        this.paperPattern = this.ctx.createPattern(c, 'repeat');
    };

    Renderer.prototype.shakeScreen = function (mag) {
        if (this.quality === 'low') return;
        this.shake.mag = Math.max(this.shake.mag, mag);
        this.shake.t = 0;
    };

    // ===================== 背景 =====================
    Renderer.prototype.background = function (themeName) {
        var key = themeName + '|' + this.quality;
        if (this.bgCache[key]) return this.bgCache[key];
        var c = global.document.createElement('canvas');
        c.width = W;
        c.height = H;
        var g = c.getContext('2d');
        var theme = THEMES[themeName] || THEMES.gobi;
        var rng = Util.createRng(hash(themeName));

        // 天空
        var sky = g.createLinearGradient(0, 0, 0, H);
        sky.addColorStop(0, theme.sky[0]);
        sky.addColorStop(0.55, theme.sky[1]);
        sky.addColorStop(1, theme.sky[2]);
        g.fillStyle = sky;
        g.fillRect(0, 0, W, H);

        // 太阳 / 光源
        var sunX = 980, sunY = 150;
        if (themeName === 'gobi' || themeName === 'nuclear') { sunX = 1010; sunY = 190; }
        if (themeName === 'sunrise') { sunX = 320; sunY = 300; }
        if (themeName === 'campus') { sunX = 200; sunY = 120; }
        if (themeName === 'lab') { sunX = 640; sunY = 60; }
        var halo = g.createRadialGradient(sunX, sunY, 10, sunX, sunY, 260);
        halo.addColorStop(0, theme.sun);
        halo.addColorStop(1, 'rgba(255,255,255,0)');
        g.fillStyle = halo;
        g.fillRect(0, 0, W, H);
        if (themeName !== 'lab') {
            g.fillStyle = theme.sun;
            g.beginPath();
            g.arc(sunX, sunY, 46, 0, Math.PI * 2);
            g.fill();
        }

        // 远景山脊 / 建筑剪影
        drawRidge(g, rng, 430, 70, theme.far, 0.55);
        drawRidge(g, rng, 500, 55, theme.mid, 0.75);

        if (themeName === 'campus') drawCampus(g, theme);
        if (themeName === 'lab') drawLabWall(g, theme);
        if (themeName === 'nuclear') drawMushroom(g);
        if (themeName === 'gobi' || themeName === 'sunrise') drawTents(g, theme, themeName);

        drawRidge(g, rng, 570, 40, theme.near, 0.92);

        // 地平线雾气
        var haze = g.createLinearGradient(0, 400, 0, 640);
        haze.addColorStop(0, 'rgba(255,255,255,0)');
        haze.addColorStop(1, theme.haze);
        g.fillStyle = haze;
        g.fillRect(0, 380, W, 280);

        this.bgCache[key] = c;
        return c;
    };

    function drawRidge(g, rng, baseY, amp, color, alpha) {
        g.save();
        g.globalAlpha = alpha;
        g.fillStyle = color;
        g.beginPath();
        g.moveTo(-40, H);
        var y = baseY;
        for (var x = -40; x <= W + 40; x += 40) {
            y = baseY - Math.sin(x * 0.004 + rng() * 2) * amp * (0.4 + rng() * 0.6);
            g.lineTo(x, y);
        }
        g.lineTo(W + 40, H);
        g.closePath();
        g.fill();
        g.restore();
    }

    function drawTents(g, theme, themeName) {
        g.save();
        g.globalAlpha = 0.85;
        g.fillStyle = themeName === 'sunrise' ? '#6d4636' : '#b9a17c';
        var tents = [[520, 566, 46], [600, 570, 34], [1080, 562, 40]];
        tents.forEach(function (t) {
            g.beginPath();
            g.moveTo(t[0] - t[2], t[1]);
            g.lineTo(t[0], t[1] - t[2] * 0.82);
            g.lineTo(t[0] + t[2], t[1]);
            g.closePath();
            g.fill();
        });
        // 观测塔
        g.fillStyle = 'rgba(70,50,36,0.8)';
        g.fillRect(200, 470, 10, 100);
        g.fillRect(232, 470, 10, 100);
        g.fillRect(196, 466, 52, 8);
        g.restore();
    }

    function drawCampus(g, theme) {
        g.save();
        g.globalAlpha = 0.9;
        g.fillStyle = theme.near;
        // 教学楼
        g.fillRect(360, 392, 300, 180);
        g.fillStyle = 'rgba(240,235,215,0.35)';
        for (var r = 0; r < 3; r++) {
            for (var c = 0; c < 7; c++) {
                g.fillRect(378 + c * 40, 410 + r * 48, 22, 26);
            }
        }
        g.fillStyle = '#8d3a30';
        g.fillRect(486, 356, 48, 36);       // 门楼
        g.fillStyle = '#c9c2ac';
        g.fillRect(504, 300, 5, 58);        // 旗杆
        g.fillStyle = '#b03a2e';
        g.beginPath();
        g.moveTo(509, 302); g.lineTo(548, 314); g.lineTo(509, 326);
        g.closePath();
        g.fill();
        g.restore();
    }

    function drawLabWall(g, theme) {
        g.save();
        g.fillStyle = 'rgba(28,31,36,0.85)';
        g.fillRect(0, 200, W, 420);
        // 管道与仪器
        g.strokeStyle = 'rgba(150,160,170,0.35)';
        g.lineWidth = 12;
        g.beginPath();
        g.moveTo(0, 250); g.lineTo(W, 250);
        g.stroke();
        g.lineWidth = 8;
        g.beginPath();
        g.moveTo(120, 250); g.lineTo(120, 470);
        g.moveTo(1120, 250); g.lineTo(1120, 430);
        g.stroke();
        // 仪表盘
        var rng = Util.createRng(77);
        for (var i = 0; i < 7; i++) {
            var x = 220 + i * 130;
            g.fillStyle = 'rgba(40,46,54,0.9)';
            roundRect(g, x, 300, 74, 54, 6);
            g.fill();
            g.strokeStyle = 'rgba(170,190,200,0.5)';
            g.lineWidth = 2;
            g.stroke();
            g.strokeStyle = 'rgba(226,190,120,0.8)';
            g.beginPath();
            g.moveTo(x + 37, 350);
            g.lineTo(x + 37 - 14 + rng() * 28, 312 + rng() * 10);
            g.stroke();
        }
        // 吊灯光锥
        var coneX = 640;
        var cone = g.createLinearGradient(coneX, 120, coneX, 640);
        cone.addColorStop(0, 'rgba(255,232,180,0.30)');
        cone.addColorStop(1, 'rgba(255,232,180,0)');
        g.fillStyle = cone;
        g.beginPath();
        g.moveTo(coneX - 26, 120);
        g.lineTo(coneX + 26, 120);
        g.lineTo(coneX + 260, 640);
        g.lineTo(coneX - 260, 640);
        g.closePath();
        g.fill();
        g.fillStyle = 'rgba(255,240,200,0.9)';
        g.beginPath();
        g.arc(coneX, 112, 12, 0, Math.PI * 2);
        g.fill();
        g.restore();
    }

    function drawMushroom(g) {
        var cx = 900, baseY = 520, topY = 296;
        g.save();
        g.globalAlpha = 0.42;
        g.fillStyle = '#5b3c30';
        // 尘柱
        g.beginPath();
        g.moveTo(cx - 30, baseY);
        g.bezierCurveTo(cx - 14, baseY - 70, cx - 26, topY + 70, cx - 62, topY + 34);
        g.lineTo(cx + 62, topY + 34);
        g.bezierCurveTo(cx + 26, topY + 70, cx + 14, baseY - 70, cx + 30, baseY);
        g.closePath();
        g.fill();
        // 云盖：多团叠加，形成翻涌感
        var blobs = [
            [0, 0, 88, 44], [-72, 14, 56, 32], [72, 14, 56, 32],
            [-42, -18, 50, 30], [46, -18, 50, 30], [0, -30, 62, 34]
        ];
        blobs.forEach(function (b) {
            g.beginPath();
            g.ellipse(cx + b[0], topY + b[1], b[2], b[3], 0, 0, Math.PI * 2);
            g.fill();
        });
        // 地面扬尘
        g.globalAlpha = 0.26;
        g.beginPath();
        g.ellipse(cx, baseY, 190, 26, 0, 0, Math.PI * 2);
        g.fill();
        g.restore();
    }

    // ===================== 主绘制 =====================
    /**
     * @param {Simulation} sim
     * @param {ParticleSystem} particles
     * @param {object} view { aiming, trajectory, paused, hint }
     */
    Renderer.prototype.render = function (sim, particles, view) {
        view = view || {};
        var ctx = this.ctx;
        this.time += 1 / 60;
        this._theme = sim.level.theme || 'gobi';

        ctx.setTransform(this.dpr, 0, 0, this.dpr, 0, 0);
        ctx.clearRect(0, 0, this.cssWidth, this.cssHeight);

        // 震动
        var sx = 0, sy = 0;
        if (this.shake.mag > 0.2) {
            sx = (Math.random() - 0.5) * this.shake.mag;
            sy = (Math.random() - 0.5) * this.shake.mag;
            this.shake.mag *= 0.88;
        }

        ctx.save();
        ctx.translate(this.viewX + sx * this.viewScale, this.viewY + sy * this.viewScale);
        ctx.scale(this.viewScale, this.viewScale);

        // 背景（含主题）
        ctx.drawImage(this.background(sim.level.theme), 0, 0);

        // 地面
        this.drawGround(ctx, sim.groundY);

        // 构件（含飞行中的投射物）
        var bodies = sim.world.bodies;
        for (var i = 0; i < bodies.length; i++) {
            var b = bodies[i];
            if (b.isStatic) continue;
            this.drawBody(ctx, b);
        }

        // 粒子
        if (particles) particles.draw(ctx);

        // 弹弓与投射物
        this.drawSlingshot(ctx, sim, view);

        // 轨迹预测
        if (view.trajectory && view.trajectory.length) {
            this.drawTrajectory(ctx, view.trajectory, sim);
        }

        // 瞄准辅助
        if (view.aiming) this.drawAimMeter(ctx, sim);

        // 纸张质感与暗角
        this.drawOverlay(ctx);

        ctx.restore();
    };

    Renderer.prototype.drawGround = function (ctx, groundY) {
        var theme = THEMES[this._theme] || THEMES.gobi;
        ctx.save();
        var grad = ctx.createLinearGradient(0, groundY, 0, H + 40);
        grad.addColorStop(0, theme.ground[0]);
        grad.addColorStop(1, theme.ground[1]);
        ctx.fillStyle = grad;
        ctx.fillRect(-40, groundY, W + 80, H - groundY + 60);
        ctx.strokeStyle = 'rgba(90,64,40,0.55)';
        ctx.lineWidth = 3;
        ctx.beginPath();
        ctx.moveTo(-40, groundY);
        ctx.lineTo(W + 40, groundY);
        ctx.stroke();
        // 地表纹理
        var rng = Util.createRng(4242);
        ctx.fillStyle = 'rgba(90,64,40,0.18)';
        for (var i = 0; i < 90; i++) {
            var x = rng() * W;
            var y = groundY + 6 + rng() * 80;
            ctx.fillRect(x, y, 12 + rng() * 26, 2);
        }
        ctx.restore();
    };

    Renderer.prototype.drawOverlay = function (ctx) {
        if (this.paperPattern) {
            ctx.save();
            ctx.globalAlpha = 0.10;
            ctx.fillStyle = this.paperPattern;
            ctx.fillRect(0, 0, W, H);
            ctx.restore();
        }
        var v = this._vignette;
        if (!v) {
            v = this._vignette = ctx.createRadialGradient(W / 2, H / 2, H * 0.35, W / 2, H / 2, H * 0.85);
            v.addColorStop(0, 'rgba(0,0,0,0)');
            v.addColorStop(1, 'rgba(60,40,25,0.35)');
        }
        ctx.fillStyle = v;
        ctx.fillRect(0, 0, W, H);
    };

    // ===================== 构件绘制 =====================
    Renderer.prototype.drawBody = function (ctx, b) {
        if (b.shape === 'circle') {
            if (b.material === 'target') this.drawTarget(ctx, b);
            else if (b.material === 'projectile') this.drawEmblem(ctx, b, b.r);
            else this.drawGlassBall(ctx, b);
        } else {
            this.drawBox(ctx, b);
        }
    };

    Renderer.prototype.drawBox = function (ctx, b) {
        var x = b.x - b.hw, y = b.y - b.hh, w = b.w, h = b.h;
        var hpRatio = b.data && b.data.maxHp ? Math.max(0, Math.min(1, b.data.hp / b.data.maxHp)) : 1;
        ctx.save();
        ctx.shadowColor = 'rgba(60,40,25,0.35)';
        ctx.shadowBlur = this.quality === 'low' ? 0 : 10;
        ctx.shadowOffsetY = 3;

        if (b.material === 'glass') {
            var gg = ctx.createLinearGradient(x, y, x + w, y + h);
            gg.addColorStop(0, 'rgba(222,242,248,0.62)');
            gg.addColorStop(1, 'rgba(150,200,218,0.78)');
            ctx.fillStyle = gg;
            roundRect(ctx, x, y, w, h, 3);
            ctx.fill();
            ctx.shadowBlur = 0;
            ctx.strokeStyle = 'rgba(110,160,180,0.95)';
            ctx.lineWidth = 2;
            ctx.stroke();
            ctx.strokeStyle = 'rgba(255,255,255,0.7)';
            ctx.lineWidth = 2;
            ctx.beginPath();
            ctx.moveTo(x + 4, y + h * 0.18);
            ctx.lineTo(x + w - 4, y + h * 0.10);
            ctx.stroke();
        } else if (b.material === 'wood') {
            var wg = ctx.createLinearGradient(x, y, x, y + h);
            wg.addColorStop(0, '#b07d43');
            wg.addColorStop(0.5, '#8b5a2b');
            wg.addColorStop(1, '#6b4423');
            ctx.fillStyle = wg;
            roundRect(ctx, x, y, w, h, 4);
            ctx.fill();
            ctx.shadowBlur = 0;
            ctx.strokeStyle = '#5b3a1c';
            ctx.lineWidth = 2;
            ctx.stroke();
            // 木纹
            ctx.strokeStyle = 'rgba(90,58,28,0.45)';
            ctx.lineWidth = 1.4;
            var lines = Math.max(2, Math.floor(Math.min(w, h) / 12));
            for (var i = 1; i < lines; i++) {
                var t = i / lines;
                ctx.beginPath();
                if (w >= h) {
                    ctx.moveTo(x + 4, y + h * t);
                    ctx.lineTo(x + w - 4, y + h * t);
                } else {
                    ctx.moveTo(x + w * t, y + 4);
                    ctx.lineTo(x + w * t, y + h - 4);
                }
                ctx.stroke();
            }
        } else if (b.material === 'steel') {
            var sg = ctx.createLinearGradient(x, y, x + w, y);
            sg.addColorStop(0, '#9aa6b3');
            sg.addColorStop(0.45, '#6e7b8b');
            sg.addColorStop(1, '#4f5a67');
            ctx.fillStyle = sg;
            roundRect(ctx, x, y, w, h, 4);
            ctx.fill();
            ctx.shadowBlur = 0;
            ctx.strokeStyle = '#3f4854';
            ctx.lineWidth = 2;
            ctx.stroke();
            ctx.fillStyle = 'rgba(220,228,236,0.55)';
            var rivets = [[x + 7, y + 7], [x + w - 7, y + 7], [x + 7, y + h - 7], [x + w - 7, y + h - 7]];
            rivets.forEach(function (p) {
                ctx.beginPath();
                ctx.arc(p[0], p[1], 2.6, 0, Math.PI * 2);
                ctx.fill();
            });
        } else {
            var stg = ctx.createLinearGradient(x, y, x, y + h);
            stg.addColorStop(0, '#9d958a');
            stg.addColorStop(1, '#6f6960');
            ctx.fillStyle = stg;
            roundRect(ctx, x, y, w, h, 5);
            ctx.fill();
            ctx.shadowBlur = 0;
            ctx.strokeStyle = '#55504a';
            ctx.lineWidth = 2.2;
            ctx.stroke();
            // 石斑
            var deco = b.data._deco;
            if (!deco) {
                deco = [];
                var rng = Util.createRng(hash(b.id));
                var count = Math.max(4, Math.round((w * h) / 900));
                for (var k = 0; k < count; k++) {
                    deco.push([x + 4 + rng() * (w - 8), y + 4 + rng() * (h - 8), 1.2 + rng() * 2.4]);
                }
                b.data._deco = deco;
            }
            ctx.fillStyle = 'rgba(60,56,50,0.28)';
            deco.forEach(function (d) {
                ctx.beginPath();
                ctx.arc(d[0], d[1], d[2], 0, Math.PI * 2);
                ctx.fill();
            });
        }

        // 破损裂纹
        if (hpRatio < 0.75) this.drawCracks(ctx, b, hpRatio);
        ctx.restore();
    };

    Renderer.prototype.drawCracks = function (ctx, b, hpRatio) {
        var cracks = hpRatio < 0.35 ? 3 : (hpRatio < 0.6 ? 2 : 1);
        var rng = Util.createRng(hash(b.id) + 7);
        ctx.save();
        ctx.strokeStyle = 'rgba(45,30,20,0.65)';
        ctx.lineWidth = 1.8;
        for (var i = 0; i < cracks; i++) {
            var sx = b.x - b.hw + rng() * b.w;
            var sy = b.y - b.hh + rng() * b.h;
            ctx.beginPath();
            ctx.moveTo(sx, sy);
            var px = sx, py = sy;
            for (var s = 0; s < 3; s++) {
                px += (rng() - 0.5) * b.w * 0.5;
                py += (rng() - 0.5) * b.h * 0.5;
                ctx.lineTo(px, py);
            }
            ctx.stroke();
        }
        ctx.restore();
    };

    Renderer.prototype.drawGlassBall = function (ctx, b) {
        ctx.save();
        var grad = ctx.createRadialGradient(b.x - b.r * 0.35, b.y - b.r * 0.4, b.r * 0.15, b.x, b.y, b.r);
        grad.addColorStop(0, 'rgba(255,255,255,0.95)');
        grad.addColorStop(0.6, 'rgba(200,232,242,0.8)');
        grad.addColorStop(1, 'rgba(140,190,210,0.85)');
        ctx.fillStyle = grad;
        ctx.beginPath();
        ctx.arc(b.x, b.y, b.r, 0, Math.PI * 2);
        ctx.fill();
        ctx.strokeStyle = 'rgba(110,160,180,0.9)';
        ctx.lineWidth = 2;
        ctx.stroke();
        ctx.restore();
    };

    Renderer.prototype.drawTarget = function (ctx, b) {
        var hpRatio = b.data && b.data.maxHp ? Math.max(0, Math.min(1, b.data.hp / b.data.maxHp)) : 1;
        var r = b.r;
        ctx.save();
        ctx.shadowColor = 'rgba(60,30,20,0.35)';
        ctx.shadowBlur = this.quality === 'low' ? 0 : 8;
        ctx.shadowOffsetY = 2;
        var rings = [
            [1.0, '#b0342a'],
            [0.78, '#f2e2c4'],
            [0.58, '#c0392b'],
            [0.38, '#d9a441'],
            [0.18, '#3e2723']
        ];
        rings.forEach(function (ring) {
            ctx.beginPath();
            ctx.arc(b.x, b.y, r * ring[0], 0, Math.PI * 2);
            ctx.fillStyle = ring[1];
            ctx.fill();
        });
        ctx.shadowBlur = 0;
        ctx.strokeStyle = 'rgba(60,30,20,0.6)';
        ctx.lineWidth = 2;
        ctx.beginPath();
        ctx.arc(b.x, b.y, r, 0, Math.PI * 2);
        ctx.stroke();
        // 高光
        ctx.fillStyle = 'rgba(255,255,255,0.28)';
        ctx.beginPath();
        ctx.ellipse(b.x - r * 0.3, b.y - r * 0.35, r * 0.3, r * 0.2, -0.6, 0, Math.PI * 2);
        ctx.fill();
        if (hpRatio < 0.75) this.drawCracks(ctx, b, hpRatio);
        ctx.restore();
    };

    Renderer.prototype.drawEmblem = function (ctx, b, r) {
        ctx.save();
        ctx.shadowColor = 'rgba(50,30,15,0.5)';
        ctx.shadowBlur = this.quality === 'low' ? 0 : 10;
        ctx.shadowOffsetY = 3;
        var grad = ctx.createRadialGradient(b.x - r * 0.4, b.y - r * 0.4, r * 0.2, b.x, b.y, r);
        grad.addColorStop(0, '#f6dfa8');
        grad.addColorStop(0.7, '#d9a441');
        grad.addColorStop(1, '#a9762a');
        ctx.fillStyle = grad;
        ctx.beginPath();
        ctx.arc(b.x, b.y, r, 0, Math.PI * 2);
        ctx.fill();
        ctx.shadowBlur = 0;
        ctx.strokeStyle = '#8d2f26';
        ctx.lineWidth = 2.4;
        ctx.stroke();
        ctx.beginPath();
        ctx.arc(b.x, b.y, r * 0.7, 0, Math.PI * 2);
        ctx.strokeStyle = 'rgba(141,47,38,0.75)';
        ctx.lineWidth = 1.6;
        ctx.stroke();
        // 中心五角星
        ctx.fillStyle = '#8d2f26';
        star(ctx, b.x, b.y, r * 0.55, r * 0.24, 5);
        ctx.fill();
        ctx.restore();
    };

    function star(ctx, cx, cy, outer, inner, points) {
        ctx.beginPath();
        for (var i = 0; i < points * 2; i++) {
            var rad = i % 2 === 0 ? outer : inner;
            var a = -Math.PI / 2 + i * Math.PI / points;
            var x = cx + Math.cos(a) * rad;
            var y = cy + Math.sin(a) * rad;
            if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
        }
        ctx.closePath();
    }

    // ===================== 弹弓与瞄准 =====================
    Renderer.prototype.drawSlingshot = function (ctx, sim, view) {
        var anchor = sim.anchor;
        var active = (sim.phase === 'aiming' || sim.phase === 'ready');
        var pouch = (sim.phase === 'aiming') ? sim.aim : anchor;

        // 木架
        ctx.save();
        ctx.strokeStyle = '#6b4423';
        ctx.lineCap = 'round';
        ctx.lineWidth = 14;
        ctx.beginPath();
        ctx.moveTo(anchor.x, sim.groundY);
        ctx.lineTo(anchor.x, anchor.y + 34);
        ctx.stroke();
        ctx.lineWidth = 11;
        ctx.beginPath();
        ctx.moveTo(anchor.x, anchor.y + 36);
        ctx.lineTo(anchor.x - 20, anchor.y - 6);
        ctx.moveTo(anchor.x, anchor.y + 36);
        ctx.lineTo(anchor.x + 20, anchor.y - 6);
        ctx.stroke();
        ctx.strokeStyle = 'rgba(255,235,200,0.25)';
        ctx.lineWidth = 3;
        ctx.beginPath();
        ctx.moveTo(anchor.x - 4, sim.groundY - 20);
        ctx.lineTo(anchor.x - 4, anchor.y + 40);
        ctx.stroke();
        ctx.restore();

        if (!active) return;

        // 皮筋
        ctx.save();
        ctx.strokeStyle = 'rgba(60,40,30,0.85)';
        ctx.lineWidth = 5;
        ctx.beginPath();
        ctx.moveTo(anchor.x - 20, anchor.y - 6);
        ctx.lineTo(pouch.x, pouch.y);
        ctx.stroke();
        ctx.restore();

        // 未发射的校徽停在皮兜上
        if (sim.phase === 'ready' || sim.phase === 'aiming') {
            this.drawEmblem(ctx, { x: pouch.x, y: pouch.y }, NS.SimConst.PROJECTILE_R);
        }

        ctx.save();
        ctx.strokeStyle = 'rgba(90,60,40,0.9)';
        ctx.lineWidth = 5;
        ctx.beginPath();
        ctx.moveTo(anchor.x + 20, anchor.y - 6);
        ctx.lineTo(pouch.x, pouch.y);
        ctx.stroke();
        ctx.restore();
    };

    Renderer.prototype.drawTrajectory = function (ctx, points, sim) {
        ctx.save();
        for (var i = 0; i < points.length; i++) {
            var p = points[i];
            var t = i / points.length;
            ctx.globalAlpha = 0.75 * (1 - t * 0.85);
            ctx.fillStyle = '#f7f1e2';
            ctx.beginPath();
            ctx.arc(p.x, p.y, 5 - t * 2.6, 0, Math.PI * 2);
            ctx.fill();
            ctx.globalAlpha = 0.35 * (1 - t);
            ctx.strokeStyle = '#3e2723';
            ctx.lineWidth = 1;
            ctx.stroke();
        }
        // 命中提示
        var last = points[points.length - 1];
        if (last) {
            ctx.globalAlpha = 0.85;
            ctx.strokeStyle = '#8d2f26';
            ctx.lineWidth = 2;
            ctx.beginPath();
            ctx.arc(last.x, last.y, 12, 0, Math.PI * 2);
            ctx.moveTo(last.x - 18, last.y);
            ctx.lineTo(last.x + 18, last.y);
            ctx.moveTo(last.x, last.y - 18);
            ctx.lineTo(last.x, last.y + 18);
            ctx.stroke();
        }
        ctx.restore();
        ctx.globalAlpha = 1;
    };

    Renderer.prototype.drawAimMeter = function (ctx, sim) {
        var anchor = sim.anchor;
        var power = sim.power();
        var angle = Math.atan2(-(sim.launchVelocity().y), sim.launchVelocity().x);

        ctx.save();
        // 力度环
        ctx.strokeStyle = 'rgba(62,39,35,0.35)';
        ctx.lineWidth = 6;
        ctx.beginPath();
        ctx.arc(anchor.x, anchor.y, 78, -Math.PI * 0.85, -Math.PI * 0.15);
        ctx.stroke();

        ctx.strokeStyle = power > 0.85 ? '#8d2f26' : '#8b4513';
        ctx.lineWidth = 7;
        ctx.beginPath();
        ctx.arc(anchor.x, anchor.y, 78, -Math.PI * 0.85, -Math.PI * 0.85 + Math.PI * 0.7 * power);
        ctx.stroke();

        // 发射方向
        var v = sim.launchVelocity();
        var len = Math.sqrt(v.x * v.x + v.y * v.y) || 1;
        ctx.strokeStyle = 'rgba(62,39,35,0.5)';
        ctx.lineWidth = 2;
        ctx.setLineDash([7, 7]);
        ctx.beginPath();
        ctx.moveTo(anchor.x, anchor.y);
        ctx.lineTo(anchor.x + v.x / len * 130, anchor.y + v.y / len * 130);
        ctx.stroke();
        ctx.setLineDash([]);

        // 文字
        var text = Math.round(power * 100) + '%  ' + Math.round(NS.Util.toDeg(angle)) + '°';
        ctx.font = 'bold 22px ' + this.resolveFont();
        ctx.textAlign = 'center';
        ctx.lineWidth = 5;
        ctx.strokeStyle = 'rgba(245,230,211,0.9)';
        ctx.strokeText(text, anchor.x, anchor.y + 118);
        ctx.fillStyle = '#3e2723';
        ctx.fillText(text, anchor.x, anchor.y + 118);
        ctx.restore();
    };

    NS.Renderer = Renderer;
    NS.Renderer.THEMES = THEMES;
    NS.Renderer.WORLD = { w: W, h: H };
})(typeof globalThis !== 'undefined' ? globalThis : this);
