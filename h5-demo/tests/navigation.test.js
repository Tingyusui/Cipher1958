'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { loadGame } = require('../tools/lib/load-game');

function keyboard() {
    const handlers = {};
    let storyHidden = true;
    let closed = 0;
    let returned = 0;
    const NS = loadGame(['js/ui/app.js'], {
        document: {
            addEventListener(name, handler) { handlers[name] = handler; },
            querySelector() { return { classList: { contains() { return storyHidden; } } }; }
        }
    });
    NS.App.story = { close() { closed++; storyHidden = true; } };
    NS.App.backToDesk = () => returned++;
    NS.App.wireActions();
    return {
        NS,
        showStory() { storyHidden = false; },
        press(repeat = false) {
            handlers.keydown({ key: 'Escape', repeat, preventDefault() {} });
        },
        result() { return { closed, returned }; }
    };
}

test('Esc 从档案、密信与设置返回书桌，主界面和游戏内不误跳转（B-9）', () => {
    const ui = keyboard();
    for (const name of ['briefcase', 'envelope', 'settings', 'main', 'game']) {
        ui.NS.SceneManager.current = name;
        ui.press();
    }
    assert.deepEqual(ui.result(), { closed: 0, returned: 3 });
});

test('档案 Esc 先合上重读页，再按一次才返回书桌（B-9）', () => {
    const ui = keyboard();
    ui.NS.SceneManager.current = 'briefcase';
    ui.showStory();
    ui.press();
    assert.deepEqual(ui.result(), { closed: 1, returned: 0 });
    ui.press();
    assert.deepEqual(ui.result(), { closed: 1, returned: 1 });
});

test('长按 Esc 或场景过渡中不重复触发导航', () => {
    const ui = keyboard();
    ui.NS.SceneManager.current = 'briefcase';
    ui.press(true);
    ui.NS.SceneManager.busy = true;
    ui.press();
    assert.deepEqual(ui.result(), { closed: 0, returned: 0 });
});
