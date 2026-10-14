/**
 * 《密信·1958》H5 —— 粒子特效（碎屑、尘土、飘分）
 *
 * 纯数据 + 绘制，不参与物理与胜负判定。
 */
(function (global) {
    'use strict';

    var NS = global.C1958 = global.C1958 || {};

    var COLORS = {
        glass: ['#d8eef4', '#b7d9e4', '#eef8fb'],
        wood: ['#8b5a2b', '#6b4423', '#a8763f'],
        stone: ['#8d8579', '#6f6960', '#a49b8d'],
        steel: ['#8d99a6', '#6e7b8b'],
        target: ['#c0392b', '#d9a441', '#f2e2c4'],
        ink: ['#3e2723', '#5d4037']
    };

    function ParticleSystem(opts) {
        opts = opts || {};
        this.items = [];
        this.max = opts.max || 420;
        this.quality = opts.quality || 'medium';
        this.rng = (NS.Util ? NS.Util.createRng(20261013) : Math.random);
    }

    /**
     * 飘分文字用的字体栈。字体栈只在 css/style.css 定义一次，
     * 这里不缓存构造时的值，避免样式表晚于脚本生效时把回退字体固化下来。
     */
    ParticleSystem.prototype.font = function () {
        return (NS.Util && NS.Util.canvasFont) ? NS.Util.canvasFont() : 'KaiTi, STKaiti, serif';
    };

    ParticleSystem.prototype.setQuality = function (q) {
        this.quality = q;
        this.max = q === 'low' ? 160 : (q === 'high' ? 640 : 420);
    };

    ParticleSystem.prototype.clear = function () {
        this.items.length = 0;
    };

    ParticleSystem.prototype.count = function () {
        return this.items.length;
    };

    ParticleSystem.prototype.push = function (p) {
        if (this.items.length >= this.max) this.items.shift();
        this.items.push(p);
    };

    var scaleFactor = function (q) {
        return q === 'low' ? 0.45 : (q === 'high' ? 1.25 : 1);
    };

    /** 构件被摧毁时的碎屑 */
    ParticleSystem.prototype.debris = function (material, x, y, size) {
        var palette = COLORS[material] || COLORS.wood;
        var n = Math.round((material === 'glass' ? 18 : 12) * scaleFactor(this.quality));
        for (var i = 0; i < n; i++) {
            var a = this.rng() * Math.PI * 2;
            var sp = 60 + this.rng() * 320;
            this.push({
                type: 'debris',
                x: x + (this.rng() - 0.5) * (size || 20),
                y: y + (this.rng() - 0.5) * (size || 20),
                vx: Math.cos(a) * sp,
                vy: Math.sin(a) * sp - 90,
                rot: this.rng() * Math.PI,
                vr: (this.rng() - 0.5) * 10,
                size: 3 + this.rng() * 6,
                color: palette[(this.rng() * palette.length) | 0],
                life: 0,
                maxLife: 0.8 + this.rng() * 0.9,
                gravity: 1200,
                drag: 0.6
            });
        }
    };

    /** 撞击尘土 */
    ParticleSystem.prototype.dust = function (x, y, strength) {
        var n = Math.round((4 + strength * 10) * scaleFactor(this.quality));
        for (var i = 0; i < n; i++) {
            var a = this.rng() * Math.PI * 2;
            var sp = 20 + this.rng() * 90 * (0.5 + strength);
            this.push({
                type: 'dust',
                x: x, y: y,
                vx: Math.cos(a) * sp,
                vy: Math.sin(a) * sp - 30,
                size: 6 + this.rng() * 14,
                color: '#e8d4b8',
                life: 0,
                maxLife: 0.5 + this.rng() * 0.6,
                gravity: -60,
                drag: 2.2
            });
        }
    };

    /** 飘分文字 */
    ParticleSystem.prototype.scoreText = function (x, y, text, color) {
        this.push({
            type: 'text',
            x: x, y: y,
            vx: (this.rng() - 0.5) * 30,
            vy: -70,
            text: String(text),
            color: color || '#8b4513',
            size: 30,
            life: 0,
            maxLife: 1.2,
            gravity: -20,
            drag: 1.4
        });
    };

    ParticleSystem.prototype.update = function (dt) {
        var items = this.items;
        for (var i = items.length - 1; i >= 0; i--) {
            var p = items[i];
            p.life += dt;
            if (p.life >= p.maxLife) {
                items.splice(i, 1);
                continue;
            }
            var drag = p.drag || 0;
            p.vy += (p.gravity || 0) * dt;
            if (drag) {
                var k = Math.max(0, 1 - drag * dt);
                p.vx *= k;
                p.vy *= k;
            }
            p.x += p.vx * dt;
            p.y += p.vy * dt;
            if (p.vr) p.rot += p.vr * dt;
        }
    };

    ParticleSystem.prototype.draw = function (ctx) {
        var items = this.items;
        for (var i = 0; i < items.length; i++) {
            var p = items[i];
            var t = p.life / p.maxLife;
            var alpha = 1 - t * t;
            ctx.save();
            ctx.globalAlpha = Math.max(0, alpha);
            if (p.type === 'debris') {
                ctx.translate(p.x, p.y);
                ctx.rotate(p.rot);
                ctx.fillStyle = p.color;
                ctx.fillRect(-p.size / 2, -p.size / 2, p.size, p.size * 0.7);
            } else if (p.type === 'dust') {
                ctx.fillStyle = p.color;
                ctx.beginPath();
                ctx.arc(p.x, p.y, p.size * (0.6 + t), 0, Math.PI * 2);
                ctx.fill();
            } else if (p.type === 'text') {
                ctx.fillStyle = p.color;
                ctx.font = 'bold ' + p.size + 'px ' + this.font();
                ctx.textAlign = 'center';
                ctx.strokeStyle = 'rgba(245,230,211,0.9)';
                ctx.lineWidth = 4;
                ctx.strokeText(p.text, p.x, p.y);
                ctx.fillText(p.text, p.x, p.y);
            }
            ctx.restore();
        }
        ctx.globalAlpha = 1;
    };

    NS.Particles = {
        System: ParticleSystem,
        COLORS: COLORS
    };
})(typeof globalThis !== 'undefined' ? globalThis : this);
