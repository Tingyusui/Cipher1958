'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { PROJECT, OWNERS, SLUG, inspectCatalog } = require('./mission-catalog-check');

const [owner, slug, ...extra] = process.argv.slice(2);
if (!Object.hasOwn(OWNERS, owner) || !SLUG.test(slug ?? '') || extra.length) {
  console.error('用法：npm run mission:new -- <rongjin|qp0901|flyto> <英文短名>');
  process.exit(1);
}

const { packages, errors } = inspectCatalog();
const key = `${owner}/${slug}`;
if (errors.length || packages.has(key)) {
  console.error(errors.length ? errors.join('\n') : `任务包已存在：${key}`);
  process.exit(1);
}

const start = OWNERS[owner];
const ids = [...packages.values()].map(mission => mission.id).filter(id => id >= start && id < start + 10000);
const id = Math.max(start - 1, ...ids) + 1;
if (id >= start + 10000) {
  console.error(`${owner} 的任务 ID 范围已用完`);
  process.exit(1);
}

const folder = path.join(PROJECT, 'missions', key);
fs.mkdirSync(path.dirname(folder), { recursive: true });
fs.mkdirSync(folder);
for (const name of ['mission.json', 'level.tscn', 'level.gd']) {
  const template = fs.readFileSync(path.join(__dirname, 'mission-template', name), 'utf8');
  fs.writeFileSync(path.join(folder, name), template.replaceAll('__ID__', String(id)).replaceAll('__KEY__', key));
}
console.log(`已创建 ${key}（ID ${id}）。预览：npm run mission:preview -- ${key}`);
