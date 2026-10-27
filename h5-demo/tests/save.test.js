/**
 * 存档与设置逻辑测试
 *
 * 覆盖两条路径：
 *   1. 有 localStorage（用内存实现模拟真实浏览器）
 *   2. 无 localStorage（隐私模式 / 受限环境，退化为内存存档）
 */
'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { loadGame } = require('../tools/lib/load-game');

/** 简易 localStorage 替身 */
function fakeStorage() {
    const map = new Map();
    return {
        get length() { return map.size; },
        getItem: k => (map.has(k) ? map.get(k) : null),
        setItem: (k, v) => { map.set(k, String(v)); },
        removeItem: k => { map.delete(k); },
        clear: () => map.clear(),
        _raw: map
    };
}

const storage = fakeStorage();
const NS = loadGame(null, { localStorage: storage });
const { Save } = NS;

test('默认存档：初始只解锁第一关，设置为默认值', () => {
    const data = Save.defaults();
    assert.equal(data.maxUnlocked, 1);
    assert.equal(data.version, Save.VERSION);
    assert.equal(Object.keys(data.levels).length, 0);
    assert.equal(typeof data.settings.musicVolume, 'number');
    assert.equal(data.settings.language, 'zh');
});

test('localStorage 可用时走真实读写路径', () => {
    assert.equal(Save.available, true);
    storage.clear();
    const data = Save.load();
    data.maxUnlocked = 3;
    Save.save(data);
    assert.ok(storage.getItem(Save.KEY), '应写入 localStorage');
    assert.equal(Save.load().maxUnlocked, 3);
});

test('通关记录：解锁下一关、取最高星级与最高分、累计尝试次数', () => {
    storage.clear();
    const data = Save.load();

    let out = Save.recordResult(data, 1, { won: true, stars: 2, score: 800 });
    assert.equal(out.unlockedLevel, 2);
    assert.equal(out.isNewBest, true);
    assert.equal(data.maxUnlocked, 2);

    out = Save.recordResult(data, 1, { won: true, stars: 3, score: 500 });
    assert.equal(out.isNewBest, false, '低于历史最高分不算新纪录');
    assert.equal(Save.levelRecord(data, 1).stars, 3, '星级取历史最高');
    assert.equal(Save.levelRecord(data, 1).best, 800, '分数取历史最高');
    assert.equal(Save.levelRecord(data, 1).attempts, 2);

    Save.recordResult(data, 1, { won: false, stars: 0, score: 100 });
    assert.equal(Save.levelRecord(data, 1).cleared, true, '失败不应清空已通关标记');
    assert.equal(data.maxUnlocked, 2, '失败不应解锁新关卡');
    assert.equal(Save.totalStars(data), 3);
});

test('解锁判定：未通关的关卡保持锁定', () => {
    storage.clear();
    const data = Save.load();
    Save.recordResult(data, 1, { won: true, stars: 1, score: 500 });
    assert.equal(Save.isUnlocked(data, 1), true);
    assert.equal(Save.isUnlocked(data, 2), true);
    assert.equal(Save.isUnlocked(data, 3), false);
});

test('当前密信（队首）：由「未通关的下一封」推导，可复现（E-2 / E-17）', () => {
    storage.clear();
    let data = Save.load();
    assert.equal(Save.queueHead(data), 1, '新存档的队首是第一封');

    Save.recordResult(data, 1, { won: true, stars: 2, score: 900 });
    assert.equal(Save.queueHead(data), 2, '通关后队首前移');

    // 即便存档被改乱（maxUnlocked 很大但记录不全），队首仍由完成记录推导
    data.maxUnlocked = 5;
    assert.equal(Save.queueHead(data), 2, '队首不读 maxUnlocked');

    Save.recordResult(data, 2, { won: true, stars: 1, score: 700 });
    Save.recordResult(data, 3, { won: true, stars: 1, score: 700 });
    Save.recordResult(data, 4, { won: true, stars: 1, score: 700 });
    assert.equal(Save.queueHead(data), 5);
    assert.equal(Save.isAllDelivered(data), false);
    assert.equal(Save.clearedCount(data), 4);

    Save.recordResult(data, 5, { won: true, stars: 3, score: 2700 });
    assert.equal(Save.queueHead(data), null, '全部送达后没有队首');
    assert.equal(Save.isAllDelivered(data), true, '主界面据此显示空信封（M-5）');
    assert.equal(Save.clearedCount(data), 5);
});

test('队首不受失败记录影响：没通关就还停在那一封', () => {
    storage.clear();
    const data = Save.load();
    Save.recordResult(data, 1, { won: false, stars: 0, score: 120 });
    assert.equal(Save.queueHead(data), 1);
    assert.equal(Save.clearedCount(data), 0);
    assert.equal(Save.isAllDelivered(data), false);
});

test('版本迁移：未知版本号的存档被丢弃，避免脏数据', () => {
    storage.clear();
    storage.setItem(Save.KEY, JSON.stringify({ version: 999, maxUnlocked: 5, levels: {} }));
    assert.equal(Save.load().maxUnlocked, 1);
});

test('损坏数据：非 JSON / 空值时安全回落', () => {
    storage.clear();
    storage.setItem(Save.KEY, '{ this is not json');
    assert.equal(Save.load().maxUnlocked, 1);

    storage.setItem(Save.KEY, 'null');
    assert.equal(Save.load().maxUnlocked, 1);

    storage.clear();
    assert.equal(Save.load().maxUnlocked, 1);
});

test('重置：清空 localStorage 中的存档', () => {
    storage.clear();
    const data = Save.load();
    Save.recordResult(data, 1, { won: true, stars: 3, score: 1200 });
    assert.ok(storage.getItem(Save.KEY));
    Save.reset();
    assert.equal(storage.getItem(Save.KEY), null);
    assert.equal(Save.load().maxUnlocked, 1);
});

test('无 localStorage 环境：退化为内存存档且不抛异常', () => {
    const NS2 = loadGame();      // 沙箱中没有 localStorage
    assert.equal(NS2.Save.available, false);
    const data = NS2.Save.load();
    data.maxUnlocked = 4;
    NS2.Save.save(data);
    assert.equal(NS2.Save.load().maxUnlocked, 4);
});

test('存储中途失效：读取最新内存进度，恢复写入后持久化', () => {
    const disk = fakeStorage();
    let blocked = false;
    const localStorage = {
        getItem: k => disk.getItem(k),
        setItem(k, v) { if (blocked) throw new Error('quota'); disk.setItem(k, v); },
        removeItem: k => disk.removeItem(k)
    };
    const { Save: fallback } = loadGame(null, { localStorage, console: { warn() {} } });
    const data = fallback.defaults();
    fallback.save(data);
    blocked = true;
    fallback.recordResult(data, 1, { won: true, stars: 2, score: 900 });
    assert.equal(fallback.queueHead(fallback.load()), 2);
    assert.equal(JSON.parse(disk.getItem(fallback.KEY)).levels['1'], undefined);
    blocked = false;
    fallback.save(fallback.load());
    assert.equal(JSON.parse(disk.getItem(fallback.KEY)).levels['1'].cleared, true);
    assert.equal(fallback.load().updatedAt, JSON.parse(disk.getItem(fallback.KEY)).updatedAt);
    assert.ok(fallback.load().updatedAt > 2 ** 32, '毫秒时间戳不截断为 32 位');
});

test('清除存储失败：本次会话仍保持已重置状态', () => {
    const disk = fakeStorage();
    let blocked = false;
    const localStorage = {
        getItem: k => disk.getItem(k),
        setItem: (k, v) => disk.setItem(k, v),
        removeItem(k) { if (blocked) throw new Error('denied'); disk.removeItem(k); }
    };
    const { Save: fallback } = loadGame(null, { localStorage });
    fallback.recordResult(fallback.defaults(), 1, { won: true, stars: 2, score: 900 });
    blocked = true;
    fallback.reset();
    assert.equal(fallback.queueHead(fallback.load()), 1);
    assert.equal(fallback.clearedCount(fallback.load()), 0);
});
