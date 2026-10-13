/**
 * Node 端加载器：在 vm 沙箱中按浏览器顺序加载纯逻辑模块。
 * 供单元测试与 tools/ 下的离线工具复用。
 */
'use strict';

const fs = require('fs');
const path = require('path');
const vm = require('vm');

const ROOT = path.resolve(__dirname, '..', '..');

/** 纯逻辑模块（不依赖 DOM），顺序与 index.html 中的加载顺序一致 */
const LOGIC_FILES = [
    'js/core/util.js',
    'js/core/i18n.js',
    'js/core/save.js',
    'js/data/materials.js',
    'js/data/levels.js',
    'js/engine/physics.js',
    'js/engine/simulation.js'
];

function loadGame(extraFiles, extraGlobals) {
    const sandbox = {
        console,
        Math,
        Date,
        JSON,
        Object,
        Array,
        Number,
        String,
        Boolean,
        Infinity,
        NaN,
        isNaN,
        parseInt,
        parseFloat,
        performance: { now: () => Number(process.hrtime.bigint()) / 1e6 }
    };
    if (extraGlobals) Object.assign(sandbox, extraGlobals);
    sandbox.globalThis = sandbox;
    sandbox.window = sandbox;
    vm.createContext(sandbox);

    const files = LOGIC_FILES.concat(extraFiles || []);
    for (const rel of files) {
        const abs = path.join(ROOT, rel);
        vm.runInContext(fs.readFileSync(abs, 'utf8'), sandbox, { filename: abs });
    }
    return sandbox.C1958;
}

module.exports = { loadGame, ROOT, LOGIC_FILES };
