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
