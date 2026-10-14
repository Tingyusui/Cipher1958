/**
 * 《密信·1958》H5 —— 通用工具层
 *
 * 本文件不依赖 DOM，可在浏览器与 Node 中同时运行（便于单元测试）。
 * 所有模块统一挂载到全局命名空间 C1958 下。
 */
(function (global) {
    'use strict';

    var NS = global.C1958 = global.C1958 || {};

    // ===== 数学 =====
    function clamp(v, min, max) {
        return v < min ? min : (v > max ? max : v);
    }

    function lerp(a, b, t) {
        return a + (b - a) * t;
    }

    function smoothstep(t) {
        t = clamp(t, 0, 1);
        return t * t * (3 - 2 * t);
    }

    function dist2(ax, ay, bx, by) {
        var dx = bx - ax, dy = by - ay;
        return dx * dx + dy * dy;
    }

    function dist(ax, ay, bx, by) {
        return Math.sqrt(dist2(ax, ay, bx, by));
    }

    function toRad(deg) { return deg * Math.PI / 180; }
    function toDeg(rad) { return rad * 180 / Math.PI; }

    /** 把向量限制在最大长度内 */
    function clampLength(x, y, maxLen) {
        var len = Math.sqrt(x * x + y * y);
        if (len <= maxLen || len === 0) return { x: x, y: y };
        var k = maxLen / len;
        return { x: x * k, y: y * k };
    }

    // ===== 随机 =====
    /** mulberry32：确定性伪随机，便于回放与测试 */
    function createRng(seed) {
        var a = (seed >>> 0) || 0x9e3779b9;
        return function () {
            a |= 0; a = (a + 0x6D2B79F5) | 0;
            var t = Math.imul(a ^ (a >>> 15), 1 | a);
            t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
            return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
        };
    }

    function rand(rng, min, max) {
        return min + rng() * (max - min);
    }

    function pick(rng, arr) {
        return arr[Math.floor(rng() * arr.length) % arr.length];
    }

    // ===== 矩形 =====
    function rectsOverlap(a, b) {
        return a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y;
    }

    function pointInRect(px, py, r) {
        return px >= r.x && px <= r.x + r.w && py >= r.y && py <= r.y + r.h;
    }

    // ===== 事件总线 =====
    function EventBus() {
        this._handlers = {};
    }
    EventBus.prototype.on = function (type, fn) {
        (this._handlers[type] = this._handlers[type] || []).push(fn);
        return this;
    };
    EventBus.prototype.off = function (type, fn) {
        var list = this._handlers[type];
        if (!list) return this;
        var i = list.indexOf(fn);
        if (i >= 0) list.splice(i, 1);
        return this;
    };
    EventBus.prototype.emit = function (type, payload) {
        var list = this._handlers[type];
        if (!list) return this;
        for (var i = 0; i < list.length; i++) {
            try {
                list[i](payload);
            } catch (err) {
                if (global.console) global.console.error('[EventBus] ' + type, err);
            }
        }
        return this;
    };

    // ===== 其他 =====
    /** 0 -> "0", 12345 -> "12,345" */
    function formatNumber(n) {
        return String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
    }

    /** 高精度时间戳（毫秒） */
    function now() {
        if (global.performance && typeof global.performance.now === 'function') {
            return global.performance.now();
        }
        return Date.now();
    }

    /** 深拷贝纯数据对象（关卡定义等） */
    function clone(obj) {
        if (obj === null || typeof obj !== 'object') return obj;
        if (Array.isArray(obj)) {
            var arr = new Array(obj.length);
            for (var i = 0; i < obj.length; i++) arr[i] = clone(obj[i]);
            return arr;
        }
        var out = {};
        for (var k in obj) {
            if (Object.prototype.hasOwnProperty.call(obj, k)) out[k] = clone(obj[k]);
        }
        return out;
    }

    /**
     * 读取 Canvas 文字要用的字体栈。
     *
     * 字体栈只在 css/style.css 里定义一次（:root 的 --font-calligraphy，
     * 并通过 #game-canvas 的 font-family 暴露），这里在运行时读出来，
     * 避免 CSS 与 JS 两处各写一份、换字体时漏改。
     *
     * @param {Element} [el] 承载字体样式的元素，默认取 #game-canvas
     * @returns {string} 去掉引号的字体栈，可直接拼进 ctx.font
     */
    function canvasFont(el) {
        var doc = global.document;
        if (!doc || !global.getComputedStyle) return 'KaiTi, STKaiti, serif';
        try {
            if (!el) el = doc.getElementById('game-canvas');
            if (!el) return 'KaiTi, STKaiti, serif';
            var family = global.getComputedStyle(el).fontFamily || '';
            family = family.replace(/["']/g, '').trim();
            return (family && family !== 'none') ? family : 'KaiTi, STKaiti, serif';
        } catch (e) {
            return 'KaiTi, STKaiti, serif';
        }
    }

    NS.Util = {
        canvasFont: canvasFont,
        clamp: clamp,
        lerp: lerp,
        smoothstep: smoothstep,
        dist: dist,
        dist2: dist2,
        toRad: toRad,
        toDeg: toDeg,
        clampLength: clampLength,
        createRng: createRng,
        rand: rand,
        pick: pick,
        rectsOverlap: rectsOverlap,
        pointInRect: pointInRect,
        formatNumber: formatNumber,
        now: now,
        clone: clone,
        EventBus: EventBus
    };
})(typeof globalThis !== 'undefined' ? globalThis : this);
