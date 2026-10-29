#!/usr/bin/env node
/**
 * 看板数据生成器 · 《密信·1958》
 *
 * 把「只有跑一遍才知道的事实」写进 board/generated.js，供 board/index.html 读取：
 *   - git 实况：提交总数、按类型分布、最近提交、活跃度
 *   - 功能改动台账：CHANGELOG.md 的记录 + 未登记/待回填统计（复用 changelog-check.js）
 *   - 代码规模：各工程文件数与行数
 *   - 自检结果：Godot 数据、界面、导航（H5 已冻结，不再执行）
 *
 * 用法：
 *   node tools/board-gen.js            # 生成（含自检，约 10 秒）
 *   node tools/board-gen.js --fast     # 跳过自检，只生成 git / 台账 / 代码规模
 *   node tools/board-gen.js --stdout   # 只打印，不写文件
 *
 * 注意：board/generated.js 是**生成物**，不要手改；人工维护的进度与契约状态写在 board/status.js。
 */

'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { execFileSync, spawnSync } = require('node:child_process');
const { parseGodotCheck } = require('./lib/check-results');

const ROOT = path.resolve(__dirname, '..');
const OUT = path.join(ROOT, 'board', 'generated.js');
const H5 = path.join(ROOT, 'h5-demo');

const opts = {
  fast: process.argv.includes('--fast'),
  stdout: process.argv.includes('--stdout'),
};

// ---------------------------------------------------------------- git 实况

function git(args) {
  return execFileSync('git', args, { cwd: ROOT, encoding: 'utf8' }).trim();
}

function collectGit() {
  const total = Number(git(['rev-list', '--count', 'HEAD']));
  const first = git(['log', '--reverse', '--pretty=%ad', '--date=short']).split('\n')[0];
  const lastLine = git(['log', '-1', '--pretty=%h|%ad|%s', '--date=short']);
  const [sha, date, ...rest] = lastLine.split('|');

  const log = git(['log', '--pretty=%h|%ad|%s', '--date=short', 'HEAD']).split('\n');
  const byType = {};
  let last7 = 0;
  const weekAgo = new Date(Date.now() - 7 * 864e5).toISOString().slice(0, 10);
  for (const line of log) {
    const [, d, ...subjectParts] = line.split('|');
    const subject = subjectParts.join('|');
    const match = subject.match(/^([a-z]+)(\(|:|!)/);
    const type = match ? match[1] : 'other';
    byType[type] = (byType[type] || 0) + 1;
    if (d >= weekAgo) last7++;
  }

  const recent = log.slice(0, 12).map((line) => {
    const [s, d, ...subjectParts] = line.split('|');
    return { sha: s, date: d, subject: subjectParts.join('|') };
  });

  return {
    totalCommits: total,
    firstCommitDate: first,
    head: { sha, date, subject: rest.join('|') },
    branch: git(['rev-parse', '--abbrev-ref', 'HEAD']),
    // 排除看板生成物自身：它每次生成都会变化，算进「未提交改动」只会造成自指噪声
    dirty: git(['status', '--porcelain']).split('\n')
      .filter(Boolean)
      .filter((line) => !line.endsWith('board/generated.js')).length,
    commitsLast7Days: last7,
    byType,
    recent,
  };
}

// ---------------------------------------------------------------- 台账统计

function collectChangelog() {
  const run = spawnSync(process.execPath, [path.join(ROOT, 'tools', 'changelog-check.js'), '--json'], {
    cwd: ROOT,
    encoding: 'utf8',
  });
  let report = null;
  try {
    report = JSON.parse(run.stdout);
  } catch {
    return { available: false, note: 'changelog-check.js 输出无法解析' };
  }
  if (!report) return { available: false, note: 'changelog-check.js 无输出' };

  const entries = [];
  const text = fs.readFileSync(path.join(ROOT, 'CHANGELOG.md'), 'utf8');
  let inFence = false;
  let currentDate = '';
  for (const rawLine of text.split('\n')) {
    const line = rawLine.trim();
    if (/^```/.test(line)) {
      inFence = !inFence;
      continue;
    }
    if (inFence) continue;
    const dateMatch = line.match(/^###\s+(\d{4}-\d{2}-\d{2})/);
    if (dateMatch) currentDate = dateMatch[1];
    const match = line.match(/^-\s+(CHG-\d{4})\s*\|(.+)$/);
    if (!match) continue;
    const [type, area, summary, ...kvParts] = match[2].split('|').map((s) => s.trim());
    const kv = {};
    for (const piece of kvParts) {
      const eq = piece.indexOf('=');
      if (eq > 0) kv[piece.slice(0, eq).trim()] = piece.slice(eq + 1).trim();
    }
    entries.push({
      id: match[1],
      date: currentDate,
      type,
      area,
      summary,
      clauses: kv.clauses && kv.clauses !== '—' ? kv.clauses.split(',').map((s) => s.trim()) : [],
      commits: kv.commit ? kv.commit.split(',').map((s) => s.trim()) : [],
      evidence: kv.evidence || '',
      pending: (kv.commit || '').includes('pending'),
    });
  }

  entries.sort((a, b) => (a.date === b.date ? b.id.localeCompare(a.id) : b.date.localeCompare(a.date)));

  return {
    available: true,
    ok: report.ok,
    counts: report.counts,
    entries,
    unregistered: report.unregistered,
    pending: report.pending,
    errors: report.errors,
    warnings: report.warnings,
  };
}

// ---------------------------------------------------------------- 代码规模

const SKIP_FILES = new Set(['generated.js']);

function countLines(dir, extensions) {
  if (!fs.existsSync(dir)) return { files: 0, lines: 0 };
  let files = 0;
  let lines = 0;
  const walk = (current) => {
    for (const item of fs.readdirSync(current, { withFileTypes: true })) {
      if (item.name === 'node_modules' || item.name === '.godot' || item.name === 'dist') continue;
      if (SKIP_FILES.has(item.name)) continue;
      const full = path.join(current, item.name);
      if (item.isDirectory()) walk(full);
      else if (extensions.some((ext) => item.name.endsWith(ext))) {
        files++;
        lines += fs.readFileSync(full, 'utf8').split('\n').length;
      }
    }
  };
  walk(dir);
  return { files, lines };
}

function collectCode() {
  return {
    h5: {
      label: 'h5-demo 源码与工具',
      ...countLines(path.join(H5, 'js'), ['.js']),
      tests: countLines(path.join(H5, 'tests'), ['.js']),
      tools: countLines(path.join(H5, 'tools'), ['.js']),
      css: countLines(path.join(H5, 'css'), ['.css']),
    },
    godotDemo: {
      label: 'cipher-1958-demo',
      scripts: countLines(path.join(ROOT, 'cipher-1958-demo', 'scripts'), ['.gd']),
      scenes: countLines(path.join(ROOT, 'cipher-1958-demo', 'scenes'), ['.tscn']),
    },
    godotMain: {
      label: 'cipher-1958（主工程）',
      scripts: countLines(path.join(ROOT, 'cipher-1958'), ['.gd']),
      scenes: countLines(path.join(ROOT, 'cipher-1958'), ['.tscn']),
    },
    board: countLines(path.join(ROOT, 'board'), ['.js', '.css', '.html']),
  };
}

// ---------------------------------------------------------------- 自检

// ---------------------------------------------------------------- Godot 端自检
/**
 * 定位 Godot 可执行文件，顺序与 tools/godot-bin.sh 保持一致：
 * $GODOT_BIN → 仓库根的 .godot-bin（本机文件，不入库）→ macOS 的 .app 包。
 * 各人安装位置不同（Windows 是解压出来的单个 exe），所以不能写死绝对路径。
 */
function resolveGodotBin() {
  if (process.env.GODOT_BIN && fs.existsSync(process.env.GODOT_BIN)) return process.env.GODOT_BIN;
  const pointer = path.join(ROOT, '.godot-bin');
  if (fs.existsSync(pointer)) {
    const cand = fs.readFileSync(pointer, 'utf8').split(/\r?\n/)[0].trim();
    if (cand && fs.existsSync(cand)) return cand;
  }
  const macBundle = '/Applications/Godot_mono.app/Contents/MacOS/Godot';
  return fs.existsSync(macBundle) ? macBundle : null;
}

/**
 * 跑 Godot 的静态自检、界面冒烟与真实导航。
 * 不跑 5 关可通关性（那是 1.5 分钟的真实时间），要看那部分用 `npm run godot:arena`。
 */
function runGodotChecks() {
  const demo = path.join(ROOT, 'cipher-1958-demo');
  const result = { ran: false, static: null, smoke: null, nav: null, error: null };
  if (!fs.existsSync(path.join(demo, 'project.godot'))) {
    result.error = 'cipher-1958-demo 不存在，跳过自检';
    return result;
  }
  const godot = resolveGodotBin();
  if (!godot) {
    result.error = '找不到 Godot：请设 GODOT_BIN，或在仓库根放一行绝对路径的 .godot-bin（该文件不入库）';
    return result;
  }
  const env = { ...process.env, HOME: process.env.GODOT_CHECK_HOME || '/tmp/godot-check-home' };
  /**
   * 自检输出有两种：通过时 `SELFCHECK_OK 64`，失败时 `SELFCHECK_FAIL 2/64` + 逐条 ✗。
   * 失败也要把「共几项、过了几项、差哪几项」取出来——只报 0 项会让人分不清
   * 是玩法坏了，还是本机缺了个不入库的字体文件。
   */
  const TAGS = { static: 'SELFCHECK', smoke: 'SMOKE', nav: 'NAV' };
  result.ran = true;
  for (const [key, scene] of [['static', 'test_runner'], ['smoke', 'screen_smoke'], ['nav', 'nav_probe']]) {
    try {
      const run = spawnSync(godot, ['--headless', '--path', demo, `res://scenes/debug/${scene}.tscn`], {
        encoding: 'utf8', env, timeout: 120000, stdio: ['ignore', 'pipe', 'pipe'],
      });
      result[key] = parseGodotCheck(TAGS[key], `${run.stdout || ''}\n${run.stderr || ''}`, run.status);
      if (run.error) result[key].note = run.error.message;
    } catch (error) {
      const out = `${error.stdout || ''}${error.stderr || ''}`;
      result[key] = { ...parseGodotCheck(TAGS[key], out, 1), note: String(error.message).slice(0, 200) };
    }
  }
  return result;
}

// ---------------------------------------------------------------- 输出

function main() {
  const generated = {
    generatedAt: new Date().toISOString(),
    generatedAtLocal: new Date().toLocaleString('zh-CN', { timeZone: 'Asia/Shanghai', hour12: false }),
    generator: 'tools/board-gen.js',
    git: collectGit(),
    changelog: collectChangelog(),
    code: collectCode(),
    checks: { ran: false, retired: true, note: 'H5 已于 2026-10-29 停止维护，不再执行其校验或跨端比对' },
    godotChecks: opts.fast ? { ran: false, note: '本次使用 --fast，未执行自检' } : runGodotChecks(),
    font: null,
  };

  const banner =
    '// 本文件由 tools/board-gen.js 自动生成，请勿手改。\n' +
    '// 人工维护的进度 / 契约状态写在 board/status.js；重新生成：node tools/board-gen.js\n';
  const payload = `${banner}window.BOARD_GENERATED = ${JSON.stringify(generated, null, 2)};\n`;

  if (opts.stdout) {
    process.stdout.write(payload);
  } else {
    fs.mkdirSync(path.dirname(OUT), { recursive: true });
    fs.writeFileSync(OUT, payload, 'utf8');
  }

  const c = generated.changelog.counts || {};
  console.log('看板数据已生成 · board/generated.js');
  console.log('─'.repeat(60));
  console.log(`生成时间   : ${generated.generatedAtLocal}`);
  console.log(`提交总数   : ${generated.git.totalCommits}（近 7 天 ${generated.git.commitsLast7Days}）`);
  console.log(`台账记录   : ${c.entries || 0} 条；未登记功能改动 ${c.unregistered ?? '?'} 个；待回填 ${c.pending ?? 0} 条`);
  if (generated.checks.ran) {
    const t = generated.checks.tests;
    const l = generated.checks.levels;
    console.log(`单元测试   : ${t ? `${t.pass} 通过 / ${t.fail} 失败` : '未取得结果'}`);
    console.log(`关卡验证   : ${l ? `${l.passCount}/${l.total} 可通关` : '未取得结果'}`);
  } else {
    console.log('H5        : 已冻结，不执行校验');
  }
  const g = generated.godotChecks || {};
  if (g.ran) {
    const parts = [];
    if (g.static) {
      parts.push(g.static.ok
        ? `静态 ${g.static.count} 项`
        : `静态 ${g.static.count}/${g.static.total} 项通过，未通过：${g.static.failures.join('；') || '见日志'}`);
    }
    if (g.smoke) parts.push(`冒烟 ${g.smoke.count} 项${g.smoke.ok ? '' : '（未通过）'}`);
    if (g.nav) {
      parts.push(g.nav.ok
        ? `导航 ${g.nav.count} 项`
        : `导航 ${g.nav.count}/${g.nav.total} 项通过，未通过：${g.nav.failures.join('；') || '见日志'}`);
    }
    console.log(`Godot 自检 : ${parts.join(' · ') || '未取得结果'}`);
  } else if (g.error) {
    console.log(`Godot 自检 : ${g.error}`);
  }
  console.log('─'.repeat(60));
  console.log('打开看板   : open board/index.html');
  return 0;
}

process.exit(main());
