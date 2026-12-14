'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { inspectCatalog } = require('../tools/mission-catalog-check');

const manifest = id => ({
  id, scored: false, replayable: true, draft: false,
  title: { zh: '来信' },
  background: { zh: ['背景一', '背景二', '背景三'] },
  mission: { zh: '行动' },
  strategy: { zh: ['先完成第一步', '再核对结果'] },
  reply: { received: '来信收悉。', completed: '所托之事已办妥。', note: '记录已归档。' },
});

function fixture(t) {
  const project = fs.mkdtempSync(path.join(os.tmpdir(), 'cipher-missions-'));
  t.after(() => fs.rmSync(project, { recursive: true, force: true }));
  const root = path.join(project, 'missions');
  fs.mkdirSync(root);
  function add(key, mission, scene = '[gd_scene format=3]') {
    const folder = path.join(root, key);
    fs.mkdirSync(folder, { recursive: true });
    fs.writeFileSync(path.join(folder, 'mission.json'), JSON.stringify(mission));
    fs.writeFileSync(path.join(folder, 'level.tscn'), scene);
  }
  function order(keys) {
    fs.writeFileSync(path.join(root, 'release_order.json'), JSON.stringify(keys));
  }
  order([]);
  return { project, add, order };
}

test('三个作者可以独立新增，发行顺序可选、可重排且不影响 ID', t => {
  const { project, add, order } = fixture(t);
  assert.deepEqual(inspectCatalog(project).errors, []);
  add('rongjin/one', manifest(10014));
  add('qp0901/two', manifest(20042));
  add('flyto/three', { ...manifest(30007), draft: true });
  for (const keys of [[], ['qp0901/two', 'rongjin/one'], ['rongjin/one', 'qp0901/two']]) {
    order(keys);
    const result = inspectCatalog(project);
    assert.deepEqual(result.errors, []);
    assert.deepEqual(result.order, keys);
    assert.equal(result.packages.get('qp0901/two').id, 20042);
    assert.equal(result.packages.size, 3);
  }
});

test('拒绝跨包依赖、作者 ID 越界、重复 ID、无效文本、草稿和未知发行项', t => {
  const { project, add, order } = fixture(t);
  add('rongjin/one', { ...manifest(10014), draft: true });
  add('rongjin/two', manifest(10014));
  add('flyto/three', { ...manifest(20042), reply: { received: ' ' } },
    '[ext_resource type="Script" path="res://missions/rongjin/one/level.gd" id="1"]');
  order(['rongjin/one', 'rogue/missing', 'rongjin/two', 'rongjin/two']);
  const errors = inspectCatalog(project).errors.join('\n');
  for (const expected of [/依赖越过任务边界/, /ID 必须在/, /ID 重复/, /reply.received/, /包含草稿/, /未知任务包/, /重复引用/]) {
    assert.match(errors, expected);
  }
});

test('行动建议显式为 null 时省略，缺少字段或条目不足时仍报错', t => {
  const { project, add } = fixture(t);
  const mission = manifest(20042);
  add('qp0901/one', { ...mission, strategy: null });
  assert.deepEqual(inspectCatalog(project).errors, []);

  delete mission.strategy;
  add('qp0901/one', mission);
  assert.match(inspectCatalog(project).errors.join('\n'), /行动建议 strategy\.zh/);

  add('qp0901/one', { ...mission, strategy: { zh: ['先完成第一步'] } });
  assert.match(inspectCatalog(project).errors.join('\n'), /行动建议 strategy\.zh/);
});

test('允许单句回函，拒绝空白正文或与三段回函混用', t => {
  const { project, add } = fixture(t);
  const mission = manifest(20042);
  add('qp0901/finale', { ...mission, reply: { text: '我们都记得' } });
  assert.deepEqual(inspectCatalog(project).errors, []);

  add('qp0901/finale', { ...mission, reply: { ...mission.reply, text: ' ' } });
  assert.match(inspectCatalog(project).errors.join('\n'), /缺少简短回函 reply\.text/);
  assert.match(inspectCatalog(project).errors.join('\n'), /简短回函只填写 reply\.text/);
});
