'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { parseGodotCheck } = require('../tools/lib/check-results');

test('成功标记不能掩盖 stderr 引擎错误', () => {
  const result = parseGodotCheck('SMOKE', 'SMOKE_OK 104\nERROR: certificate failure\n');
  assert.equal(result.ok, false);
  assert.equal(result.count, 104);
  assert.equal(result.errors, 1);
  assert.match(result.failures[0], /certificate failure/);
});

test('非零退出与失败标记都阻止通过，保留断言计数', () => {
  assert.equal(parseGodotCheck('NAV', 'NAV_OK 13', 1).ok, false);
  const failed = parseGodotCheck('NAV', 'NAV_FAIL 2/13\n  ✗ 跳转失败');
  assert.equal(failed.ok, false);
  assert.equal(failed.count, 11);
  assert.equal(failed.total, 13);
  assert.equal(parseGodotCheck('NAV', '').ok, false);
  assert.equal(parseGodotCheck('NAV', 'NAV_OK 13').ok, true);
});
