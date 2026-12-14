'use strict';

const fs = require('node:fs');
const path = require('node:path');
const PROJECT = path.resolve(__dirname, '..', 'cipher-1958');
const OWNERS = { rongjin: 10000, qp0901: 20000, flyto: 30000 };
const SAMPLE_KEY = 'framework/sample';
const SAMPLE_ID = 9000;
const SLUG = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;
const PACKAGE_KEY = /^(rongjin|qp0901|flyto)\/[a-z0-9]+(?:-[a-z0-9]+)*$/;
const SHARED_RESOURCES = new Set([
  'ui/theme.tres', 'scenes/menu/mission_result.tscn', 'scripts/mission_stage/throw_stage.gd',
  'scripts/mission_stage/stage_art.gd',
]);
const hasText = value => typeof value === 'string' && Boolean(value.trim());
const hasLines = (value, minimum) => Array.isArray(value)
  && value.length >= minimum && value.every(hasText);

function readJson(file, errors) {
  try {
    return JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch (error) {
    errors.push(`${file}：${error.message}`);
    return null;
  }
}

function validatePackage(owner, mission) {
  const errors = [];
  if (!mission || typeof mission !== 'object' || Array.isArray(mission)) return ['描述文件必须是对象'];
  if (owner === 'framework') {
    if (mission.id !== SAMPLE_ID) errors.push(`样板 ID 必须为 ${SAMPLE_ID}`);
  } else if (!Number.isSafeInteger(mission.id) || mission.id < OWNERS[owner] || mission.id >= OWNERS[owner] + 10000) {
    errors.push(`任务 ID 必须在 ${OWNERS[owner]}–${OWNERS[owner] + 9999} 内`);
  }
  for (const key of ['scored', 'replayable', 'draft']) {
    if (typeof mission[key] !== 'boolean') errors.push(`缺少布尔字段 ${key}`);
  }
  if (!hasText(mission.title?.zh)) errors.push('缺少标题 title.zh');
  if (!hasLines(mission.background?.zh, 3)) errors.push('历史背景 background.zh 至少需要三段');
  if (!hasText(mission.mission?.zh)) errors.push('缺少任务 mission.zh');
  if (mission.strategy !== null && !hasLines(mission.strategy?.zh, 2)) {
    errors.push('行动建议 strategy.zh 至少需要两条，按契约省略时将 strategy 设为 null');
  }
  const replySections = ['received', 'completed', 'note'];
  if (Object.hasOwn(mission.reply ?? {}, 'text')) {
    if (!hasText(mission.reply?.text)) errors.push('缺少简短回函 reply.text');
    if (replySections.some(key => Object.hasOwn(mission.reply, key))) {
      errors.push('简短回函只填写 reply.text');
    }
  } else {
    for (const key of replySections) {
      if (!hasText(mission.reply?.[key])) errors.push(`缺少回函段落 reply.${key}`);
    }
  }
  if ('scene' in mission) errors.push('入口固定为本目录的 level.tscn');
  return errors;
}

function checkResources(folder, key, errors) {
  for (const file of fs.readdirSync(folder, { withFileTypes: true })) {
    const filename = path.join(folder, file.name);
    if (file.isSymbolicLink()) {
      errors.push(`${filename}：任务包禁止符号链接`);
    } else if (file.isDirectory()) {
      checkResources(filename, key, errors);
    } else if (/\.(?:gd|gdshader|gdshaderinc|tscn|tres)$/.test(file.name)) {
      const source = fs.readFileSync(filename, 'utf8');
      if (/^\s*class_name\s/m.test(source)) errors.push(`${filename}：任务脚本使用本地 preload，避免全局类名冲突`);
      if (/["']uid:\/\//.test(source) && !/\.(?:tscn|tres)$/.test(file.name)) {
        errors.push(`${filename}：脚本资源引用请使用可校验的 res:// 路径`);
      }
      for (const ref of source.matchAll(/["']res:\/\/([^"']+)["']/g)) {
        const resource = ref[1];
        if (resource !== path.posix.normalize(resource) || resource.includes('\\')
          || !(resource.startsWith(`missions/${key}/`) || resource.startsWith('assets/') || SHARED_RESOURCES.has(resource))) {
          errors.push(`${filename}：依赖越过任务边界 res://${resource}`);
        }
      }
    }
  }
}

function inspectCatalog(project = PROJECT) {
  const root = path.join(project, 'missions');
  const errors = [];
  const packages = new Map();
  const ids = new Map();
  for (const owner of fs.readdirSync(root, { withFileTypes: true })) {
    if ((owner.name === 'release_order.json' || owner.name === '.DS_Store') && owner.isFile()) continue;
    if (!owner.isDirectory() || (owner.name !== 'framework' && !Object.hasOwn(OWNERS, owner.name))) {
      errors.push(`未知的任务所有者或目录：${owner.name}`);
      continue;
    }
    for (const slug of fs.readdirSync(path.join(root, owner.name), { withFileTypes: true })) {
      if (slug.name === '.DS_Store' && slug.isFile()) continue;
      const key = `${owner.name}/${slug.name}`;
      if (!slug.isDirectory() || !SLUG.test(slug.name) || (owner.name === 'framework' && key !== SAMPLE_KEY)) {
        errors.push(`非法任务目录：${key}`);
        continue;
      }
      const folder = path.join(root, key);
      const mission = readJson(path.join(folder, 'mission.json'), errors);
      errors.push(...validatePackage(owner.name, mission).map(error => `${key}：${error}`));
      if (!fs.existsSync(path.join(folder, 'level.tscn')) || !fs.statSync(path.join(folder, 'level.tscn')).isFile()) {
        errors.push(`${key}：缺少入口 level.tscn`);
      }
      checkResources(folder, key, errors);
      if (Number.isSafeInteger(mission?.id)) {
        if (ids.has(mission.id)) errors.push(`${key} 与 ${ids.get(mission.id)} 的任务 ID 重复：${mission.id}`);
        ids.set(mission.id, key);
      }
      packages.set(key, mission);
    }
  }

  const order = readJson(path.join(root, 'release_order.json'), errors);
  if (!Array.isArray(order)) {
    errors.push('发行顺序表必须为数组');
    return { packages, order: [], errors };
  }
  const scheduled = new Set();
  for (const key of order) {
    if (typeof key !== 'string' || (key !== SAMPLE_KEY && !PACKAGE_KEY.test(key)) || !packages.has(key)) {
      errors.push(`发行顺序包含未知任务包：${key}`);
    } else if (scheduled.has(key)) {
      errors.push(`发行顺序重复引用：${key}`);
    } else if (packages.get(key)?.draft !== false) {
      errors.push(`发行顺序包含草稿：${key}`);
    }
    scheduled.add(key);
  }
  return { packages, order, errors };
}

if (require.main === module) {
  const { packages, order, errors } = inspectCatalog();
  if (errors.length) {
    console.error(errors.join('\n'));
    process.exitCode = 1;
  } else if (process.argv.includes('--keys')) {
    for (const key of packages.keys()) console.log(key);
  } else {
    console.log(`任务包校验通过 · ${packages.size} 个任务包 · ${order.length} 项列入发行顺序`);
  }
}

module.exports = { PROJECT, OWNERS, SLUG, PACKAGE_KEY, inspectCatalog };
