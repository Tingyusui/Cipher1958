#!/usr/bin/env node
/**
 * 功能改动台账校验 · 《密信·1958》
 *
 * 作用：保证「每次功能改动都有台账记录」不是一句口号。
 *   1. 解析 CHANGELOG.md 里的 CHG-xxxx 记录，校验字段格式、编号唯一性、提交 sha 是否存在；
 *   2. 扫描 git 历史里所有功能类提交（feat / fix / perf / refactor），
 *      找出**没有**被任何台账记录或「免登记提交」覆盖的提交；
 *   3. 校验记录里引用的 README 契约条款是否真实存在。
 *
 * 用法：
 *   node tools/changelog-check.js                # 全量校验
 *   node tools/changelog-check.js --strict       # 把 commit=pending 也视为错误（CI / 发版前用）
 *   node tools/changelog-check.js --since v1.0   # 只校验某个提交之后的历史
 *   node tools/changelog-check.js --json         # 输出机器可读结果
 *
 * 退出码：0 = 通过（可能有警告）；1 = 有错误。
 */

'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { execFileSync } = require('node:child_process');

const ROOT = path.resolve(__dirname, '..');
const CHANGELOG = path.join(ROOT, 'CHANGELOG.md');
const README = path.join(ROOT, 'README.md');

const TYPES = ['feat', 'fix', 'perf', 'refactor', 'ui', 'narrative', 'docs', 'chore'];
const AREAS = ['h5-demo', 'cipher-1958', 'cipher-1958-demo', 'docs', 'tooling', 'art', 'board'];
const COMMIT_RE = /^(feat|fix|perf|refactor)(\([^)]*\))?!?:/;

// ---------------------------------------------------------------- 命令行参数

function parseArgs(argv) {
  const opts = { strict: false, json: false, since: null };
  for (let i = 0; i < argv.length; i++) {
    const arg = argv[i];
    if (arg === '--strict') opts.strict = true;
    else if (arg === '--json') opts.json = true;
    else if (arg === '--since') opts.since = argv[++i];
    else if (arg === '--help' || arg === '-h') opts.help = true;
    else {
      console.error(`未知参数：${arg}（--help 查看用法）`);
      process.exit(2);
    }
  }
  return opts;
}

// ---------------------------------------------------------------- 工具函数

function git(args) {
  return execFileSync('git', args, { cwd: ROOT, encoding: 'utf8' }).trimEnd();
}

function shaExists(sha) {
  try {
    execFileSync('git', ['rev-parse', '--verify', '--quiet', `${sha}^{commit}`], {
      cwd: ROOT,
      stdio: 'ignore',
    });
    return true;
  } catch {
    return false;
  }
}

// ---------------------------------------------------------------- 解析台账

const ENTRY_RE = /^-\s+(CHG-\d{4})\s*\|(.+)$/;
const EXEMPT_RE = /^\|\s*`([0-9a-f]{7,40})`\s*\|/;
const DATE_RE = /^###\s+(\d{4}-\d{2}-\d{2})/;
// 台账启用日：此日期起的 feat / fix 记录必须写 clauses= 与 evidence=；历史回填条目豁免。
const ENFORCE_SINCE = '2026-10-14';

function parseChangelog(text) {
  const entries = [];
  const exempt = [];
  const seenIds = new Map();
  const duplicateIds = [];
  const problems = [];
  let inExempt = false;
  let inFence = false;
  let currentDate = '';

  text.split('\n').forEach((rawLine, index) => {
    const lineNo = index + 1;
    const line = rawLine.trim();

    // 代码块里的示例行不是台账记录
    if (/^```/.test(line)) {
      inFence = !inFence;
      return;
    }
    if (inFence) return;

    if (/^##\s/.test(line)) inExempt = /免登记/.test(line);
    const dateMatch = line.match(DATE_RE);
    if (dateMatch) currentDate = dateMatch[1];

    const exemptMatch = line.match(EXEMPT_RE);
    if (inExempt && exemptMatch) {
      exempt.push({ sha: exemptMatch[1], line: lineNo });
      return;
    }

    const match = line.match(ENTRY_RE);
    if (!match) return;

    const parts = match[2].split('|').map((s) => s.trim());
    const [type, area, summary, ...kvParts] = parts;
    const kv = {};
    for (const piece of kvParts) {
      const eq = piece.indexOf('=');
      if (eq === -1) {
        problems.push({ line: lineNo, message: `无法解析附加字段「${piece}」（应为 key=value）` });
        continue;
      }
      kv[piece.slice(0, eq).trim()] = piece.slice(eq + 1).trim();
    }

    const entry = {
      id: match[1],
      type,
      area,
      summary: summary || '',
      clauses: kv.clauses && kv.clauses !== '—' ? kv.clauses.split(',').map((s) => s.trim()).filter(Boolean) : [],
      hasClausesField: kv.clauses !== undefined,
      commits: kv.commit ? kv.commit.split(',').map((s) => s.trim()).filter(Boolean) : [],
      evidence: kv.evidence || '',
      date: currentDate,
      line: lineNo,
    };
    entries.push(entry);

    if (seenIds.has(entry.id)) duplicateIds.push({ id: entry.id, lines: [seenIds.get(entry.id), lineNo] });
    else seenIds.set(entry.id, lineNo);

    // --- 字段校验 ---
    if (!TYPES.includes(entry.type)) {
      problems.push({ line: lineNo, message: `${entry.id} 类型「${entry.type}」不在允许集合内（${TYPES.join(' / ')}）` });
    }
    if (!AREAS.includes(entry.area)) {
      problems.push({ line: lineNo, message: `${entry.id} 影响范围「${entry.area}」不在允许集合内（${AREAS.join(' / ')}）` });
    }
    if (!entry.summary) problems.push({ line: lineNo, message: `${entry.id} 缺少摘要` });
    if (entry.commits.length === 0) problems.push({ line: lineNo, message: `${entry.id} 缺少 commit=（未提交请写 commit=pending）` });
    for (const sha of entry.commits) {
      if (sha === 'pending') continue;
      if (!/^[0-9a-f]{7,40}$/.test(sha)) {
        problems.push({ line: lineNo, message: `${entry.id} 提交号「${sha}」不是合法的短 sha` });
      } else if (!shaExists(sha)) {
        problems.push({ line: lineNo, message: `${entry.id} 引用的提交「${sha}」在仓库中不存在` });
      }
    }
  });

  return { entries, exempt, duplicateIds, problems };
}

// ---------------------------------------------------------------- 扫描 git

function featureCommits(since) {
  const range = since ? [`${since}..HEAD`] : [];
  const raw = git(['log', '--pretty=%h|%ad|%s', '--date=short', ...range, 'HEAD']);
  if (!raw) return [];
  return raw
    .split('\n')
    .map((line) => {
      const [sha, date, ...rest] = line.split('|');
      return { sha, date, subject: rest.join('|') };
    })
    .filter((c) => COMMIT_RE.test(c.subject));
}

// ---------------------------------------------------------------- 主流程

function main() {
  const opts = parseArgs(process.argv.slice(2));
  if (opts.help) {
    console.log(fs.readFileSync(__filename, 'utf8').split('*/')[0].replace(/^\/\*\*?/, '').replace(/^ \* ?/gm, ''));
    return 0;
  }

  if (!fs.existsSync(CHANGELOG)) {
    console.error(`✗ 找不到台账文件：${CHANGELOG}`);
    return 1;
  }

  const readmeText = fs.existsSync(README) ? fs.readFileSync(README, 'utf8') : '';
  // 条款前缀：M 主界面 / E 信封 / B 公文包 / G 全局 / T 文案 / P 流程 / S 设置 / L 任务框架 / W 风力关卡
  const knownClauses = new Set((readmeText.match(/\b[MEBGTPSLW]-\d+\b/g) || []));

  const changelogText = fs.readFileSync(CHANGELOG, 'utf8');
  const { entries, exempt, duplicateIds, problems } = parseChangelog(changelogText);

  const errors = [...problems];
  const warnings = [];

  for (const dup of duplicateIds) {
    errors.push({ line: dup.lines[1], message: `编号 ${dup.id} 重复（另见第 ${dup.lines[0]} 行）` });
  }

  const registered = new Set();
  const pending = [];
  for (const entry of entries) {
    for (const sha of entry.commits) {
      if (sha === 'pending') pending.push(entry);
      else registered.add(sha);
    }
    for (const clause of entry.clauses) {
      if (knownClauses.size && !knownClauses.has(clause)) {
        warnings.push({ line: entry.line, message: `${entry.id} 引用的契约条款「${clause}」在 README 中找不到` });
      }
    }
    if (/^(feat|fix|ui|narrative)$/.test(entry.type) && entry.date >= ENFORCE_SINCE) {
      if (!entry.hasClausesField) {
        warnings.push({ line: entry.line, message: `${entry.id} 属于 ${entry.type} 改动，但未标注关联的 README 条款（不涉及条款时请写 clauses=—）` });
      }
      if (!entry.evidence) {
        warnings.push({ line: entry.line, message: `${entry.id} 属于 ${entry.type} 改动，但未写 evidence=（怎么验证的？）` });
      }
    }
  }

  const allowed = new Set(exempt.map((e) => e.sha));
  const scanned = featureCommits(opts.since);
  const unregistered = scanned.filter((c) => !registered.has(c.sha) && !allowed.has(c.sha));

  for (const entry of pending) {
    const message = `${entry.id} 尚未提交（commit=pending）：提交后请回填 sha`;
    if (opts.strict) errors.push({ line: entry.line, message });
    else warnings.push({ line: entry.line, message });
  }

  // 台账里登记了、但已不在扫描范围内的提交：不算错误，只做提示
  const scannedShas = new Set(scanned.map((c) => c.sha));
  const orphan = [...registered].filter((sha) => !scannedShas.has(sha) && shaExists(sha) && opts.since);

  // 未登记的功能改动 = 校验失败（只警告不失败的话，这个脚本就是纸老虎）
  const ok = errors.length === 0 && unregistered.length === 0;
  const result = {
    ok,
    changelog: path.relative(ROOT, CHANGELOG),
    counts: {
      entries: entries.length,
      exempt: exempt.length,
      featureCommits: scanned.length,
      // 覆盖 = 有台账记录 或 已登记在「免登记提交」表
      registered: scanned.filter((c) => registered.has(c.sha) || allowed.has(c.sha)).length,
      unregistered: unregistered.length,
      pending: pending.length,
      errors: errors.length,
      warnings: warnings.length,
    },
    unregistered: unregistered.map((c) => ({ sha: c.sha, date: c.date, subject: c.subject })),
    pending: pending.map((e) => ({ id: e.id, summary: e.summary, line: e.line })),
    errors,
    warnings,
    orphan: opts.since ? orphan : [],
  };

  if (opts.json) {
    console.log(JSON.stringify(result, null, 2));
    return ok ? 0 : 1;
  }

  // --- 人读输出 ---
  const c = result.counts;
  console.log('功能改动台账校验 · CHANGELOG.md');
  console.log('─'.repeat(64));
  console.log(`台账记录      : ${c.entries} 条（免登记提交 ${c.exempt} 条）`);
  console.log(`功能类提交    : ${c.featureCommits} 个（feat / fix / perf / refactor）`);
  console.log(`已登记覆盖    : ${c.registered} / ${c.featureCommits}${opts.since ? `（--since ${opts.since}）` : ''}`);
  console.log(`未登记        : ${c.unregistered}${c.unregistered === 0 ? ' ✓' : ' ✗'}`);
  console.log(`待回填 sha    : ${c.pending}`);
  console.log('');

  if (unregistered.length) {
    console.log('✗ 以下功能改动没有台账记录（请在 CHANGELOG.md 追加 CHG-xxxx，或登记到「免登记提交」）：');
    for (const commit of unregistered) console.log(`   ${commit.sha}  ${commit.date}  ${commit.subject}`);
    console.log('');
  }

  if (pending.length) {
    console.log(`⚠ ${pending.length} 条记录仍是 commit=pending：`);
    for (const entry of pending) console.log(`   ${entry.id}（第 ${entry.line} 行） ${entry.summary}`);
    console.log('');
  }

  if (orphan.length) {
    console.log(`ℹ 有 ${orphan.length} 条台账记录引用的提交不在本次扫描范围内（正常，仅提示）`);
    console.log('');
  }

  if (errors.length) {
    console.log(`✗ 错误 ${errors.length} 条：`);
    for (const problem of errors) console.log(`   第 ${problem.line} 行  ${problem.message}`);
    console.log('');
  }

  if (warnings.length) {
    console.log(`⚠ 警告 ${warnings.length} 条（不阻塞）：`);
    for (const warning of warnings) console.log(`   第 ${warning.line} 行  ${warning.message}`);
    console.log('');
  }

  console.log('─'.repeat(64));
  if (ok) {
    console.log('✅ 通过：功能改动已全部登记');
  } else {
    const reasons = [];
    if (unregistered.length) reasons.push(`${unregistered.length} 个功能改动未登记`);
    if (errors.length) reasons.push(`${errors.length} 处台账格式错误`);
    console.log(`❌ 未通过：${reasons.join('，')}`);
    console.log('   修好后重跑：node tools/changelog-check.js');
  }
  return ok ? 0 : 1;
}

process.exit(main());
