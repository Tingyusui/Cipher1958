'use strict';

const fs = require('node:fs');
const path = require('node:path');
const ROOT = path.resolve(__dirname, '..', 'cipher-1958-demo');

function validateCatalog(catalog, exists = scene => fs.existsSync(path.join(ROOT, scene.slice(6)))) {
  if (!Array.isArray(catalog)) return ['任务目录必须为数组'];
  const errors = [];
  const ids = new Set();
  for (const mission of catalog) {
    if (!mission || typeof mission !== 'object' || Array.isArray(mission)) {
      errors.push('任务条目必须为对象');
      continue;
    }
    if (!Number.isSafeInteger(mission.id) || mission.id <= 0 || ids.has(mission.id)) {
      errors.push(`无效或重复的任务标识：${mission.id}`);
    }
    ids.add(mission.id);
    if (typeof mission.scene !== 'string' || !/^res:\/\/scenes\/[^.]+\.tscn$/.test(mission.scene) || !exists(mission.scene)) {
      errors.push(`任务 ${mission.id} 的场景不存在或路径非法`);
    }
    for (const key of ['scored', 'replayable']) {
      if (typeof mission[key] !== 'boolean') errors.push(`任务 ${mission.id} 缺少布尔字段 ${key}`);
    }
    for (const key of ['received', 'completed', 'note']) {
      if (typeof mission.reply?.[key] !== 'string' || !mission.reply[key].trim()) {
        errors.push(`任务 ${mission.id} 缺少回函段落 ${key}`);
      }
    }
  }
  return errors;
}

if (require.main === module) {
  const catalog = JSON.parse(fs.readFileSync(path.join(ROOT, 'data', 'mission_catalog.json'), 'utf8'));
  const errors = validateCatalog(catalog);
  if (errors.length) {
    console.error(errors.join('\n'));
    process.exitCode = 1;
  } else {
    console.log(`任务目录通过：${catalog.length} 项，稳定标识 / 独立场景 / 完成回函齐全`);
  }
}

module.exports = { validateCatalog };
