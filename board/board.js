/* 密信·1958 进度看板 · 渲染
   数据来源：
     window.BOARD_STATUS    —— board/status.js，人工维护（进度自评 / 契约状态 / 阶段 / 风险 / 下一步）
     window.BOARD_GENERATED —— board/generated.js，tools/board-gen.js 生成（git / 台账 / 自检 / 代码规模）
   无依赖、无网络请求，双击 index.html 即可。 */

(function () {
  'use strict';

  var S = window.BOARD_STATUS;
  var G = window.BOARD_GENERATED;

  if (!S || !G) {
    document.body.innerHTML = '<p style="padding:40px;font-size:16px">' +
      '看板数据未加载：请确认 board/status.js 与 board/generated.js 与 index.html 在同一目录。' +
      '若 generated.js 缺失，运行 <code>node tools/board-gen.js</code> 生成。</p>';
    return;
  }

  var STATUS_ORDER = ['done', 'partial', 'todo', 'unchecked'];
  var STATUS_LABEL = { done: '已达标', partial: '部分达标', todo: '未达标', unchecked: '待核查' };
  var STATUS_SHORT = { done: '达标', partial: '部分', todo: '未达标', unchecked: '待核查' };

  function esc(value) {
    return String(value == null ? '' : value)
      .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;').replace(/'/g, '&#39;');
  }

  function el(html) {
    var tpl = document.createElement('template');
    tpl.innerHTML = html.trim();
    return tpl.content;
  }

  function mount(id, html) {
    var node = document.getElementById(id);
    if (node) node.innerHTML = html;
  }

  function badge(status) {
    return '<span class="badge ' + esc(status) + '">' + esc(STATUS_LABEL[status] || status) + '</span>';
  }

  function pct(value) {
    return (Math.round(value * 10) / 10) + '%';
  }

  // ------------------------------------------------------------ 统计

  var allClauses = [];
  S.contract.groups.forEach(function (group) {
    group.clauses.forEach(function (clause) {
      allClauses.push(clause);
    });
  });

  var clauseStats = { done: 0, partial: 0, todo: 0, unchecked: 0, total: allClauses.length };
  allClauses.forEach(function (clause) {
    if (clauseStats[clause.status] != null) clauseStats[clause.status]++;
  });
  var contractRate = clauseStats.total
    ? (clauseStats.done + 0.5 * clauseStats.partial) / clauseStats.total * 100
    : 0;

  var weightSum = S.streams.reduce(function (sum, s) { return sum + (s.weight || 0); }, 0);
  var overall = weightSum
    ? S.streams.reduce(function (sum, s) { return sum + (s.weight || 0) * (s.progress || 0); }, 0) / weightSum
    : 0;

  var checks = G.checks || {};
  var log = G.changelog || {};
  var logCounts = log.counts || {};

  // ------------------------------------------------------------ 页头

  function renderHead() {
    var dirty = G.git.dirty;
    mount('head', [
      '<div class="head-top">',
      '  <h1 class="board-title">', esc(S.meta.title), ' · 进度看板',
      '    <small>', esc(S.meta.subtitle), '</small>',
      '  </h1>',
      '  <div class="head-meta">',
      '    <div>执行标准：<b>', esc(S.meta.standard), '</b></div>',
      '    <div>进度自评更新：<b>', esc(S.meta.updatedAt), '</b> ｜ 事实数据生成：<b>', esc(G.generatedAtLocal), '</b></div>',
      '    <div>分支 <b>', esc(G.git.branch), '</b> ｜ 提交 <b>', G.git.totalCommits,
      '</b> ｜ 未提交改动 <b>', dirty, '</b> 处（不含看板生成物；均为生成时刻快照）</div>',
      '  </div>',
      '</div>',
      '<p class="headline">', esc(S.headline), '</p>',
    ].join(''));
  }

  // ------------------------------------------------------------ 指标卡

  function metric(label, value, sub, tone) {
    return [
      '<div class="metric', tone ? ' ' + tone : '', '">',
      '  <div class="label">', esc(label), '</div>',
      '  <div class="value">', value, '</div>',
      '  <div class="sub">', sub, '</div>',
      '</div>',
    ].join('');
  }

  function renderMetrics() {
    var cards = [];

    cards.push(metric(
      '整体完成度（加权自评）',
      pct(overall),
      S.streams.length + ' 条模块泳道加权；纯人工判断',
      overall >= 50 ? 'is-good' : ''
    ));

    cards.push(metric(
      '契约达标率',
      pct(contractRate),
      '达标 ' + clauseStats.done + ' ｜ 部分 ' + clauseStats.partial +
      ' ｜ 未达标 ' + clauseStats.todo + ' ｜ 待核查 ' + clauseStats.unchecked,
      clauseStats.todo > 0 ? 'is-warn' : 'is-good'
    ));

    var tests = checks.tests;
    cards.push(metric(
      'H5 单元测试',
      tests ? (tests.pass + '<small> 通过</small>') : '—',
      tests ? ('失败 ' + tests.fail + ' ｜ node --test tests/*.test.js') : '本次未执行自检',
      tests && tests.ok ? 'is-good' : 'is-warn'
    ));

    var levels = checks.levels;
    cards.push(metric(
      '关卡可通关验证',
      levels ? (levels.passCount + '<small> / ' + levels.total + '</small>') : '—',
      levels && levels.ok ? '角度 × 力度网格搜索，全部在限定机会内通关' : (levels ? '存在未能通关的关卡' : '本次未执行自检'),
      levels && levels.ok ? 'is-good' : 'is-warn'
    ));

    var unreg = logCounts.unregistered || 0;
    cards.push(metric(
      '未登记的功能改动',
      unreg + '<small> 个</small>',
      '台账 ' + (logCounts.entries || 0) + ' 条 ｜ 覆盖 ' + (logCounts.registered || 0) + ' / ' + (logCounts.featureCommits || 0) +
      ' 个功能类提交 ｜ 待回填 ' + (logCounts.pending || 0),
      unreg > 0 ? 'is-warn' : 'is-good'
    ));

    var totalLines = G.code.h5.lines + G.code.h5.tests.lines + G.code.h5.tools.lines;
    var godotLines = G.code.godotDemo.scripts.lines + G.code.godotMain.scripts.lines;
    cards.push(metric(
      '代码规模',
      totalLines.toLocaleString() + '<small> 行</small>',
      'H5 源码 ' + G.code.h5.lines + ' ｜ 测试 ' + G.code.h5.tests.lines +
      ' ｜ 工具 ' + G.code.h5.tools.lines + ' ｜ Godot ' + godotLines + ' 行脚本'
    ));

    mount('metrics', cards.join(''));
  }

  // ------------------------------------------------------------ 模块泳道

  function renderLanes() {
    var html = S.streams.map(function (stream) {
      return [
        '<article class="lane">',
        '  <div class="lane-head">',
        '    <span class="lane-name">', esc(stream.name), '</span>',
        '    <span class="lane-pct">', stream.progress, '%</span>',
        '  </div>',
        '  <div class="bar"><span style="width:', stream.progress, '%"></span></div>',
        '  <div class="lane-sub">状态：', esc(stream.status), ' ｜ 权重 ', stream.weight, '%',
        stream.evidence && stream.evidence.length ? ' ｜ 证据：' + stream.evidence.map(esc).join('；') : '',
        '  </div>',
        '  <ul>', stream.facts.map(function (fact) { return '<li>' + esc(fact) + '</li>'; }).join(''), '</ul>',
        stream.next && stream.next.length
          ? '<div class="next-box"><strong>下一步</strong><ul>' +
            stream.next.map(function (item) { return '<li>' + esc(item) + '</li>'; }).join('') + '</ul></div>'
          : '',
        '</article>',
      ].join('');
    }).join('');
    mount('lanes', html);
  }

  // ------------------------------------------------------------ 阶段看板

  function renderKanban() {
    var columns = [
      { key: 'done', title: '已完成' },
      { key: 'doing', title: '进行中' },
      { key: 'todo', title: '未开始' },
    ];

    var html = columns.map(function (column) {
      var cards = [];
      S.phases.forEach(function (phase) {
        phase.items.forEach(function (item) {
          if (item.status !== column.key) return;
          cards.push([
            '<div class="card ', column.key, '">',
            '  <span class="phase">', esc(phase.title), '</span>',
            esc(item.name),
            item.note ? '<span class="note">' + esc(item.note) + '</span>' : '',
            '</div>',
          ].join(''));
        });
      });
      return [
        '<div class="kanban-col ', column.key, '">',
        '  <h3>', column.title, '（', cards.length, '）</h3>',
        cards.length ? cards.join('') : '<div class="card"><span class="note">暂无</span></div>',
        '</div>',
      ].join('');
    }).join('');

    mount('kanban', html);
  }

  // ------------------------------------------------------------ 契约矩阵

  function renderContract() {
    var legend = S.legend.map(function (item) {
      return '<span>' + badge(item.key) + esc(item.label) + ' —— ' + esc(item.note) + '</span>';
    }).join('');

    var html = S.contract.groups.map(function (group) {
      var rows = group.clauses.map(function (clause) {
        return [
          '<tr data-status="', esc(clause.status), '">',
          '  <td class="clause">', esc(clause.id), '</td>',
          '  <td class="status">', badge(clause.status), '</td>',
          '  <td>', esc(clause.note), '</td>',
          '</tr>',
        ].join('');
      }).join('');

      return [
        '<div class="contract-group">',
        '<table class="matrix">',
        '  <caption>', esc(group.title), '</caption>',
        '  <thead><tr><th>条款</th><th>状态</th><th>判断依据 / 缺口</th></tr></thead>',
        '  <tbody>', rows, '</tbody>',
        '</table>',
        '</div>',
      ].join('');
    }).join('');

    mount('contract-legend', legend);
    mount('contract', html);
  }

  function bindContractFilters() {
    var buttons = document.querySelectorAll('#contract-filters button');
    Array.prototype.forEach.call(buttons, function (button) {
      button.addEventListener('click', function () {
        var status = button.getAttribute('data-status');
        Array.prototype.forEach.call(buttons, function (other) { other.classList.remove('active'); });
        button.classList.add('active');
        Array.prototype.forEach.call(document.querySelectorAll('#contract tr[data-status]'), function (row) {
          row.classList.toggle('hidden', status !== 'all' && row.getAttribute('data-status') !== status);
        });
      });
    });
  }

  // ------------------------------------------------------------ 迁移清单

  function renderMigration() {
    var rows = S.migration.items.map(function (item) {
      return [
        '<tr>',
        '  <td class="status">', badge(item.status), '</td>',
        '  <td>', esc(item.action), '</td>',
        '  <td class="clause">', esc(item.clauses), '</td>',
        '  <td>', esc(item.where), '</td>',
        '</tr>',
      ].join('');
    }).join('');

    mount('migration', [
      '<table class="matrix">',
      '  <caption>', esc(S.migration.title), '</caption>',
      '  <thead><tr><th>状态</th><th>要求</th><th>条款</th><th>涉及位置</th></tr></thead>',
      '  <tbody>', rows, '</tbody>',
      '</table>',
      '<p class="block-note">来源：', esc(S.migration.source), '</p>',
    ].join(''));
  }

  // ------------------------------------------------------------ 台账时间线

  function renderTimeline() {
    var entries = (log.entries || []).slice();
    if (!entries.length) {
      mount('timeline', '<p class="block-note">台账里还没有记录。</p>');
      return;
    }

    var areas = [];
    entries.forEach(function (entry) {
      if (areas.indexOf(entry.area) === -1) areas.push(entry.area);
    });

    var filterHtml = ['<button class="active" data-area="all">全部 ' + entries.length + '</button>']
      .concat(areas.map(function (area) {
        var count = entries.filter(function (entry) { return entry.area === area; }).length;
        return '<button data-area="' + esc(area) + '">' + esc(area) + ' ' + count + '</button>';
      })).join('');
    mount('timeline-filters', filterHtml);

    var byDate = {};
    entries.forEach(function (entry) {
      (byDate[entry.date] = byDate[entry.date] || []).push(entry);
    });

    var html = Object.keys(byDate).sort().reverse().map(function (date) {
      var items = byDate[date].map(function (entry) {
        return [
          '<div class="tl-item" data-area="', esc(entry.area), '">',
          '  <span class="type-badge ', esc(entry.type), '">', esc(entry.type), '</span> ',
          '<span class="id">', esc(entry.id), '</span> ',
          '<b>', esc(entry.area), '</b> ',
          esc(entry.summary),
          '  <div class="meta">',
          entry.clauses.length ? '契约：' + entry.clauses.map(esc).join(' / ') + ' ｜ ' : '',
          '提交：', entry.pending
            ? '<span class="pending">pending（尚未提交）</span>'
            : entry.commits.map(function (sha) { return '<code>' + esc(sha) + '</code>'; }).join(' '),
          entry.evidence ? ' ｜ 证据：' + esc(entry.evidence) : '',
          '  </div>',
          '</div>',
        ].join('');
      }).join('');
      return '<div class="tl-date">' + esc(date) + '</div>' + items;
    }).join('');

    mount('timeline', html);

    var buttons = document.querySelectorAll('#timeline-filters button');
    Array.prototype.forEach.call(buttons, function (button) {
      button.addEventListener('click', function () {
        var area = button.getAttribute('data-area');
        Array.prototype.forEach.call(buttons, function (other) { other.classList.remove('active'); });
        button.classList.add('active');
        Array.prototype.forEach.call(document.querySelectorAll('#timeline .tl-item'), function (item) {
          item.classList.toggle('hidden', area !== 'all' && item.getAttribute('data-area') !== area);
        });
      });
    });
  }

  // ------------------------------------------------------------ 风险与下一步

  function renderRisks() {
    var levelLabel = { high: '高', mid: '中', low: '低' };
    mount('risks', S.risks.map(function (risk) {
      return '<div class="risk"><span class="lv ' + esc(risk.level) + '">' + levelLabel[risk.level] + '</span><span>' +
        esc(risk.text) + '</span></div>';
    }).join(''));

    mount('next-actions', '<ol class="next-list">' + S.next.map(function (item) {
      return '<li>' + esc(item.text) + '<span class="why">' + esc(item.why) + '</span></li>';
    }).join('') + '</ol>');
  }

  // ------------------------------------------------------------ 事实与证据

  function renderFacts() {
    var html = [];

    // 自检
    if (checks.ran) {
      var testRow = checks.tests
        ? '<tr><td>单元测试（node --test）</td><td class="' + (checks.tests.ok ? 'pass' : 'fail') + '">' +
          checks.tests.pass + ' 通过 / ' + checks.tests.fail + ' 失败 / ' + (checks.tests.todo || 0) + ' 待迁移</td></tr>'
        : '';
      var levelRows = (checks.levels && checks.levels.levels ? checks.levels.levels : []).map(function (level) {
        return '<tr><td>' + esc(level.name) + '</td><td class="' + (level.pass ? 'pass' : 'fail') + '">' +
          (level.pass
            ? '✓ ' + level.shots + ' 发 ｜ ' + level.score + ' 分 ｜ ' + '★'.repeat(level.stars || 0)
            : '✗ 剩 ' + (level.remaining != null ? level.remaining : '?') + ' 个目标') +
          '</td></tr>';
      }).join('');

      html.push([
        '<div class="fact-card">',
        '<h4>现场自检（本次生成时执行）</h4>',
        '<table>', testRow,
        checks.levels ? '<tr><td>关卡可通关</td><td class="' + (checks.levels.ok ? 'pass' : 'fail') + '">' +
          checks.levels.passCount + ' / ' + checks.levels.total + '</td></tr>' : '',
        levelRows,
        '</table>',
        checks.levels && checks.levels.levels && checks.levels.levels.length
          ? '<div style="margin-top:8px;font-size:12px;color:var(--ink-soft)">参考路径：' +
            esc(checks.levels.levels.filter(function (l) { return l.path; }).map(function (l) {
              return l.name + ' → ' + l.path;
            }).join('；')) + '</div>'
          : '',
        '</div>',
      ].join(''));
    } else {
      html.push('<div class="fact-card"><h4>现场自检</h4><p style="margin:0;font-size:13px">' +
        esc(checks.note || '本次未执行自检') + '<br>运行 <code>node tools/board-gen.js</code>（不加 --fast）后刷新本页。</p></div>');
    }

    // Godot 原型自检：静态 + 界面冒烟 + 与 H5 的数据一致性
    var godot = G.godotChecks || {};
    if (godot.ran) {
      var gRow = function (label, data) {
        if (!data) return '';
        // 未通过时把「共几项」和具体差在哪几项一起显示，避免只报一个 0 让人误判
        var count = data.total && data.total !== data.count
          ? data.count + '/' + data.total + ' 项'
          : data.count + ' 项';
        var detail = (data.failures && data.failures.length)
          ? '<br><span style="font-weight:400">' + data.failures.map(esc).join('<br>') + '</span>'
          : '';
        return '<tr><td>' + label + '</td><td class="' + (data.ok ? 'pass' : 'fail') + '">' +
          (data.ok ? '✓ ' : '✗ ') + count + detail + '</td></tr>';
      };
      html.push([
        '<div class="fact-card">',
        '<h4>Godot 原型自检（本次生成时执行）</h4>',
        '<table>',
        gRow('静态自检（字体 / 关卡数据 / 场景装配）', godot.static),
        gRow('界面冒烟（三态 / 档案 / 设置 / 暂停 / 结算）', godot.smoke),
        gRow('端到端导航（关卡 → 书桌 → 信封，真实切场景）', godot.nav),
        gRow('与 H5 逐值一致（材质 / 布局 / 叙事 / 常量）', godot.parity),
        '</table>',
        '<div style="margin-top:8px;font-size:12px;color:var(--ink-soft)">' +
        '5 关可通关性耗时约 1.5 分钟（无渲染不快进物理），单独跑：<code>npm run godot:arena</code></div>',
        '</div>',
      ].join(''));
    } else if (godot.error) {
      html.push('<div class="fact-card"><h4>Godot 原型自检</h4><p style="margin:0;font-size:13px">' +
        esc(godot.error) + '</p></div>');
    }

    // 台账
    html.push([
      '<div class="fact-card">',
      '<h4>功能改动台账（CHANGELOG.md）</h4>',
      '<table>',
      '<tr><td>台账记录</td><td>', logCounts.entries || 0, ' 条</td></tr>',
      '<tr><td>免登记提交</td><td>', logCounts.exempt || 0, ' 条</td></tr>',
      '<tr><td>功能类提交</td><td>', logCounts.featureCommits || 0, ' 个</td></tr>',
      '<tr><td>已登记覆盖</td><td class="', (logCounts.unregistered ? 'fail' : 'pass'), '">',
      (logCounts.registered || 0), ' / ', (logCounts.featureCommits || 0), '</td></tr>',
      '<tr><td>未登记</td><td class="', (logCounts.unregistered ? 'fail' : 'pass'), '">', logCounts.unregistered || 0, '</td></tr>',
      '<tr><td>待回填 sha</td><td>', logCounts.pending || 0, '</td></tr>',
      '</table>',
      '<div style="margin-top:8px;font-size:12px;color:var(--ink-soft)">校验命令：<code>node tools/changelog-check.js</code></div>',
      '</div>',
    ].join(''));

    // git
    var byType = Object.keys(G.git.byType).sort(function (a, b) { return G.git.byType[b] - G.git.byType[a]; })
      .map(function (type) {
        return '<tr><td>' + esc(type) + '</td><td>' + G.git.byType[type] + '</td></tr>';
      }).join('');
    html.push([
      '<div class="fact-card">',
      '<h4>版本库实况</h4>',
      '<table>',
      '<tr><td>提交总数</td><td>', G.git.totalCommits, '</td></tr>',
      '<tr><td>首次提交</td><td>', esc(G.git.firstCommitDate), '</td></tr>',
      '<tr><td>近 7 天提交</td><td>', G.git.commitsLast7Days, '</td></tr>',
      '<tr><td>未提交改动</td><td>', G.git.dirty, '</td></tr>',
      byType,
      '</table>',
      '<div style="margin-top:8px;font-size:12px;color:var(--ink-soft)">最近一次：<code>', esc(G.git.head.sha), '</code> ',
      esc(G.git.head.subject), '</div>',
      '</div>',
    ].join(''));

    // 代码规模
    html.push([
      '<div class="fact-card">',
      '<h4>代码规模（不含 dist 与依赖）</h4>',
      '<table>',
      '<tr><td>h5-demo 源码</td><td>', G.code.h5.files, ' 文件 / ', G.code.h5.lines, ' 行</td></tr>',
      '<tr><td>h5-demo 测试</td><td>', G.code.h5.tests.files, ' 文件 / ', G.code.h5.tests.lines, ' 行</td></tr>',
      '<tr><td>h5-demo 工具</td><td>', G.code.h5.tools.files, ' 文件 / ', G.code.h5.tools.lines, ' 行</td></tr>',
      '<tr><td>cipher-1958-demo 脚本 / 场景</td><td>', G.code.godotDemo.scripts.lines, ' / ', G.code.godotDemo.scenes.lines, ' 行</td></tr>',
      '<tr><td>cipher-1958（主工程）</td><td>', G.code.godotMain.scripts.lines + G.code.godotMain.scenes.lines, ' 行</td></tr>',
      '</table>',
      '</div>',
    ].join(''));

    // 字体
    if (G.font) {
      var missing = (G.font.missingList || []).map(function (item) {
        return item.char || item.name || ('U+' + Number(item.cp).toString(16).toUpperCase());
      });
      html.push([
        '<div class="fact-card">',
        '<h4>书法字体覆盖面</h4>',
        '<table>',
        '<tr><td>字体收录码点</td><td>', G.font.codepointsAvailable || '—', '</td></tr>',
        '<tr><td>其中汉字</td><td>', G.font.cjk || '—', '</td></tr>',
        '<tr><td>demo 实际用字</td><td>', G.font.charsUsed || '—', '</td></tr>',
        '<tr><td>字体已覆盖</td><td class="', (G.font.missingCount ? 'fail' : 'pass'), '">', G.font.charsCovered || '—', '</td></tr>',
        '<tr><td>缺字</td><td class="', (G.font.missingCount ? 'fail' : 'pass'), '">', G.font.missingCount, '</td></tr>',
        '</table>',
        missing.length ? '<div style="margin-top:8px;font-size:12px;color:var(--ink-soft)">缺席字：' +
          esc(missing.join(' ')) + '（回退系统楷体）</div>' : '',
        '</div>',
      ].join(''));
    }

    mount('facts', html.join(''));
  }

  // ------------------------------------------------------------ 页脚

  function renderFoot() {
    mount('foot', [
      '<div>刷新看板的三条命令：<code>node tools/changelog-check.js</code>（校验改动是否登记）→ ',
      '<code>node tools/board-gen.js</code>（重跑自检并生成数据）→ 刷新本页。</div>',
      '<div style="margin-top:6px">', esc(S.meta.generatedNote), '</div>',
      '<div class="sig">密信·1958 —— 重温峥嵘岁月，传承科大精神</div>',
    ].join(''));
  }

  renderHead();
  renderMetrics();
  renderLanes();
  renderKanban();
  renderContract();
  bindContractFilters();
  renderMigration();
  renderTimeline();
  renderRisks();
  renderFacts();
  renderFoot();
})();
