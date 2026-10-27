/**
 * 《密信·1958》H5 —— 存档（localStorage）
 *
 * 存档结构（版本化，便于以后迁移）：
 * {
 *   version: 1,
 *   maxUnlocked: 1,
 *   levels: { "1": { cleared: true, stars: 3, best: 1120 } },
 *   settings: { musicVolume, sfxVolume, quality, language },
 *   stats: { shots, destroyed },
 *   updatedAt: 1699999999999
 * }
 *
 * 若 localStorage 不可用（隐私模式 / file:// 受限），自动退化为内存存档，
 * 游戏依旧可以完整游玩，只是刷新后不保留。
 */
(function (global) {
    'use strict';

    var NS = global.C1958 = global.C1958 || {};
    var KEY = 'cipher1958.save.v1';
    var VERSION = 1;

    function defaults() {
        return {
            version: VERSION,
            maxUnlocked: 1,
            levels: {},
            settings: {
                musicVolume: 60,
                sfxVolume: 80,
                quality: 'medium',
                language: 'zh'
            },
            stats: { shots: 0, destroyed: 0 },
            updatedAt: 0
        };
    }

    var memoryFallback = null;
    var available = (function () {
        try {
            var k = '__c1958_probe__';
            global.localStorage.setItem(k, '1');
            global.localStorage.removeItem(k);
            return true;
        } catch (e) {
            return false;
        }
    })();

    function normalize(data) {
        var base = defaults();
        if (!data || typeof data !== 'object') return base;
        if (data.version !== VERSION) return base;      // 版本不符则重来，避免脏数据
        base.maxUnlocked = Math.max(1, data.maxUnlocked | 0);
        base.levels = data.levels && typeof data.levels === 'object' ? data.levels : {};
        for (var k in base.settings) {
            if (data.settings && data.settings[k] !== undefined) base.settings[k] = data.settings[k];
        }
        if (data.stats) base.stats = { shots: data.stats.shots | 0, destroyed: data.stats.destroyed | 0 };
        base.updatedAt = Number.isFinite(data.updatedAt) ? data.updatedAt : 0;
        return base;
    }

    function load() {
        if (memoryFallback) return normalize(memoryFallback);
        if (!available) return defaults();
        try {
            var raw = global.localStorage.getItem(KEY);
            if (!raw) return defaults();
            return normalize(JSON.parse(raw));
        } catch (e) {
            if (global.console) global.console.warn('[Save] 读取失败，使用默认存档', e);
            return defaults();
        }
    }

    function save(data) {
        data.version = VERSION;
        data.updatedAt = Date.now();
        if (!available) { memoryFallback = data; return data; }
        try {
            global.localStorage.setItem(KEY, JSON.stringify(data));
            memoryFallback = null;
        } catch (e) {
            if (global.console) global.console.warn('[Save] 写入失败', e);
            memoryFallback = data;
        }
        return data;
    }

    function reset() {
        memoryFallback = defaults();
        if (available) {
            try {
                global.localStorage.removeItem(KEY);
                memoryFallback = null;
            } catch (e) { /* 保留内存中的重置结果，不重新读出旧进度 */ }
        }
        return defaults();
    }

    // ===== 业务便捷方法 =====
    function levelRecord(data, levelId) {
        return data.levels[String(levelId)] || { cleared: false, stars: 0, best: 0 };
    }

    /** 记录一次关卡结果，返回 { record, isNewBest, unlockedLevel } */
    function recordResult(data, levelId, result) {
        var key = String(levelId);
        var rec = data.levels[key] || { cleared: false, stars: 0, best: 0 };
        var isNewBest = result.score > rec.best;
        rec.cleared = rec.cleared || !!result.won;
        rec.stars = Math.max(rec.stars || 0, result.stars || 0);
        rec.best = Math.max(rec.best || 0, result.score || 0);
        rec.attempts = (rec.attempts || 0) + 1;
        data.levels[key] = rec;

        var unlocked = null;
        if (result.won) {
            var next = levelId + 1;
            if (NS.Levels && next <= NS.Levels.count && data.maxUnlocked < next) {
                data.maxUnlocked = next;
                unlocked = next;
            }
        }
        save(data);
        return { record: rec, isNewBest: isNewBest, unlockedLevel: unlocked };
    }

    function isUnlocked(data, levelId) {
        return levelId <= data.maxUnlocked;
    }

    /**
     * 当前密信（队首）：存档中尚未通关的下一封。
     * 必须由「已完成记录」推导，而不是读 maxUnlocked —— 这样即使存档被改乱，
     * 队首依然稳定可复现（README E-2 / E-17）。
     * 全部密信已送达时返回 null（主界面据此显示空信封，M-5）。
     */
    function queueHead(data) {
        var count = (NS.Levels && NS.Levels.count) || 0;
        for (var id = 1; id <= count; id++) {
            if (!levelRecord(data, id).cleared) return id;
        }
        return null;
    }

    function isAllDelivered(data) {
        return queueHead(data) === null;
    }

    /** 已归档（已通关）的密信数量 */
    function clearedCount(data) {
        var count = (NS.Levels && NS.Levels.count) || 0;
        var n = 0;
        for (var id = 1; id <= count; id++) {
            if (levelRecord(data, id).cleared) n++;
        }
        return n;
    }

    function totalStars(data) {
        var sum = 0;
        for (var k in data.levels) sum += data.levels[k].stars || 0;
        return sum;
    }

    NS.Save = {
        KEY: KEY,
        VERSION: VERSION,
        available: available,
        defaults: defaults,
        load: load,
        save: save,
        reset: reset,
        levelRecord: levelRecord,
        recordResult: recordResult,
        isUnlocked: isUnlocked,
        queueHead: queueHead,
        isAllDelivered: isAllDelivered,
        clearedCount: clearedCount,
        totalStars: totalStars
    };
})(typeof globalThis !== 'undefined' ? globalThis : this);
