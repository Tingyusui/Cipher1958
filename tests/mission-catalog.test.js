'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { validateCatalog } = require('../tools/mission-catalog-check');

const mission = id => ({ id, scene: 'res://scenes/other/task.tscn', replayable: false, scored: false,
  reply: { received: '来信收悉。', completed: '所托之事已办妥。', note: '记录已归档。' } });

test('目录允许空、非连续 ID、重排及任意任务数量', () => {
  assert.deepEqual(validateCatalog([], () => true), []);
  assert.deepEqual(validateCatalog([mission(42), mission(7)], () => true), []);
  assert.deepEqual(validateCatalog(Array.from({ length: 12 }, (_, i) => mission(i + 100)), () => true), []);
});

test('重复 ID、缺失场景和不完整回函必须阻止通过', () => {
  assert.match(validateCatalog([mission(7), mission(7)], () => true).join(), /重复/);
  assert.match(validateCatalog([mission(7)], () => false).join(), /场景/);
  const entry = mission(7);
  entry.reply.completed = '';
  assert.match(validateCatalog([entry], () => true).join(), /completed/);
});
