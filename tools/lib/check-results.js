'use strict';

// 成功标记不能掩盖进程失败或 stderr 中的引擎错误。
function parseGodotCheck(tag, output, status = 0) {
  const passed = new RegExp(`${tag}_OK (\\d+)`).exec(output);
  const failed = new RegExp(`${tag}_FAIL (\\d+)\\/(\\d+)`).exec(output);
  const errorLines = output.match(/^(?:SCRIPT ERROR|ERROR).*$/gm) || [];
  return {
    ok: Boolean(passed) && !failed && errorLines.length === 0 && status === 0,
    count: passed ? Number(passed[1]) : failed ? Number(failed[2]) - Number(failed[1]) : 0,
    total: passed ? Number(passed[1]) : failed ? Number(failed[2]) : 0,
    failures: [
      ...(output.match(/^\s*✗ .*$/gm) || []).map(line => line.trim()),
      ...errorLines,
      ...(status !== 0 ? [`进程退出码：${status}`] : [])
    ],
    errors: errorLines.length
  };
}

module.exports = { parseGodotCheck };
