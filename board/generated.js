// 本文件由 tools/board-gen.js 自动生成，请勿手改。
// 人工维护的进度 / 契约状态写在 board/status.js；重新生成：node tools/board-gen.js
window.BOARD_GENERATED = {
  "generatedAt": "2026-10-14T10:00:46.715Z",
  "generatedAtLocal": "2026/10/14 18:00:46",
  "generator": "tools/board-gen.js",
  "git": {
    "totalCommits": 39,
    "firstCommitDate": "2026-10-09",
    "head": {
      "sha": "5f67e64",
      "date": "2026-10-14",
      "subject": "chore: 会话工作目录改由 .git/info/exclude 忽略，并忽略本地打包 zip"
    },
    "branch": "main",
    "dirty": 6,
    "commitsLast7Days": 39,
    "byType": {
      "chore": 5,
      "feat": 21,
      "fix": 7,
      "docs": 1,
      "docx": 1,
      "other": 3,
      "delete": 1
    },
    "recent": [
      {
        "sha": "5f67e64",
        "date": "2026-10-14",
        "subject": "chore: 会话工作目录改由 .git/info/exclude 忽略，并忽略本地打包 zip"
      },
      {
        "sha": "5dd5a40",
        "date": "2026-10-14",
        "subject": "feat(h5-demo): 接入郭沫若书法字体与字体工具链"
      },
      {
        "sha": "ca10422",
        "date": "2026-10-13",
        "subject": "chore: 忽略会话工作目录 .chatecnu-work/"
      },
      {
        "sha": "17f65ad",
        "date": "2026-10-13",
        "subject": "feat(h5-demo): BGM 旋律改为中科大校歌《永恒的东风》"
      },
      {
        "sha": "4235dba",
        "date": "2026-10-13",
        "subject": "fix(h5-demo): 炮弹发射后飞行全程不可见"
      },
      {
        "sha": "affaf2c",
        "date": "2026-10-13",
        "subject": "feat(h5-demo): 将 H5 玩法原型纳入版本控制"
      },
      {
        "sha": "7d65f47",
        "date": "2026-10-13",
        "subject": "chore: 同步编辑器写回的 project.godot"
      },
      {
        "sha": "28a5c4f",
        "date": "2026-10-13",
        "subject": "fix: 提交 Godot 4.4+ 生成的脚本 .uid 侧车文件"
      },
      {
        "sha": "aacf36a",
        "date": "2026-10-13",
        "subject": "chore: 提交 demo 项目的 Godot 模板文件"
      },
      {
        "sha": "e9b662b",
        "date": "2026-10-13",
        "subject": "docs: 重构 README，整理项目概述、设计与开发计划"
      },
      {
        "sha": "0324ccb",
        "date": "2026-10-13",
        "subject": "fix: 暂停菜单按钮在暂停时无法点击"
      },
      {
        "sha": "355af90",
        "date": "2026-10-13",
        "subject": "feat: 改造游戏关卡场景，添加 HUD 与暂停菜单"
      }
    ]
  },
  "changelog": {
    "available": true,
    "ok": true,
    "counts": {
      "entries": 22,
      "exempt": 9,
      "featureCommits": 28,
      "registered": 27,
      "unregistered": 0,
      "pending": 3,
      "errors": 0,
      "warnings": 3
    },
    "entries": [
      {
        "id": "CHG-0021",
        "date": "2026-10-14",
        "type": "feat",
        "area": "board",
        "summary": "新增离线网页看板 board/index.html（数据文件驱动，双击即开）",
        "clauses": [],
        "commits": [
          "pending"
        ],
        "evidence": "open board/index.html",
        "pending": true
      },
      {
        "id": "CHG-0020",
        "date": "2026-10-14",
        "type": "docs",
        "area": "tooling",
        "summary": "建立项目级功能改动台账（本文件）与登记校验脚本 tools/changelog-check.js",
        "clauses": [],
        "commits": [
          "pending"
        ],
        "evidence": "node tools/changelog-check.js",
        "pending": true
      },
      {
        "id": "CHG-0019",
        "date": "2026-10-14",
        "type": "docs",
        "area": "docs",
        "summary": "README 升级为「UI 与叙事执行标准 v0.2」：废止信封界面关卡选择，新增旁白引入状态机与密信三段式内容",
        "clauses": [
          "E-1",
          "E-2",
          "E-6",
          "E-11"
        ],
        "commits": [
          "pending"
        ],
        "evidence": "评审中，尚未提交",
        "pending": true
      },
      {
        "id": "CHG-0018",
        "date": "2026-10-14",
        "type": "feat",
        "area": "h5-demo",
        "summary": "接入郭沫若书法字体与字体工具链（修复 / 子集 / 字表清单）",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "5dd5a40"
        ],
        "evidence": "npm run font:check",
        "pending": false
      },
      {
        "id": "CHG-0017",
        "date": "2026-10-13",
        "type": "feat",
        "area": "h5-demo",
        "summary": "BGM 旋律改为中科大校歌《永恒的东风》（郭沫若词 / 吕骥曲）",
        "clauses": [
          "G-1"
        ],
        "commits": [
          "17f65ad"
        ],
        "evidence": "手测听感",
        "pending": false
      },
      {
        "id": "CHG-0016",
        "date": "2026-10-13",
        "type": "fix",
        "area": "h5-demo",
        "summary": "修复炮弹发射后飞行全程不可见（主循环漏绘投射物）",
        "clauses": [],
        "commits": [
          "4235dba"
        ],
        "evidence": "npm test",
        "pending": false
      },
      {
        "id": "CHG-0015",
        "date": "2026-10-13",
        "type": "feat",
        "area": "h5-demo",
        "summary": "将 H5 玩法原型纳入版本控制：5 关 + 自研 2D 物理引擎 + 35 项测试",
        "clauses": [],
        "commits": [
          "affaf2c"
        ],
        "evidence": "npm run verify（35 测试 + 5/5 关卡可通关）",
        "pending": false
      },
      {
        "id": "CHG-0014",
        "date": "2026-10-13",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "提交 Godot 4.4+ 生成的脚本 .uid 侧车文件，避免编辑器反复产生差异",
        "clauses": [],
        "commits": [
          "28a5c4f"
        ],
        "evidence": "",
        "pending": false
      },
      {
        "id": "CHG-0013",
        "date": "2026-10-13",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "修复暂停菜单按钮在暂停状态下无法点击（README 4.3）",
        "clauses": [],
        "commits": [
          "0324ccb"
        ],
        "evidence": "手测",
        "pending": false
      },
      {
        "id": "CHG-0012",
        "date": "2026-10-13",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "改造游戏关卡场景：加入 HUD（战果 / 剩余机会）与暂停菜单（README 4.3）",
        "clauses": [],
        "commits": [
          "355af90"
        ],
        "evidence": "",
        "pending": false
      },
      {
        "id": "CHG-0011",
        "date": "2026-10-13",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "创建设置场景（长信纸样式，音量 / 画质 / 语言）（README 4.2）",
        "clauses": [],
        "commits": [
          "cf4eef9"
        ],
        "evidence": "",
        "pending": false
      },
      {
        "id": "CHG-0010",
        "date": "2026-10-13",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "创建剧情回顾场景（公文包界面，含未解锁占位）",
        "clauses": [
          "B-1",
          "B-3"
        ],
        "commits": [
          "1125b11"
        ],
        "evidence": "⚠ 未通关占位与 B-3 冲突，待返工",
        "pending": false
      },
      {
        "id": "CHG-0009",
        "date": "2026-10-13",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "创建关卡选择场景（信封界面：关卡标题 + 翻页 + 页码）",
        "clauses": [
          "E-1",
          "E-2"
        ],
        "commits": [
          "7a51f2b"
        ],
        "evidence": "⚠ 该结构已被 v0.2 废止，待返工",
        "pending": false
      },
      {
        "id": "CHG-0008",
        "date": "2026-10-13",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "创建主菜单场景（信封 / 公文包 / 设置 / 退出）",
        "clauses": [
          "M-2",
          "M-7",
          "M-8"
        ],
        "commits": [
          "ad04bed"
        ],
        "evidence": "",
        "pending": false
      },
      {
        "id": "CHG-0007",
        "date": "2026-10-13",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "添加 GameManager autoload：场景切换、关卡数据、设置持久化",
        "clauses": [],
        "commits": [
          "b89e5f2"
        ],
        "evidence": "",
        "pending": false
      },
      {
        "id": "CHG-0006",
        "date": "2026-10-13",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "添加 UI 主题与系统中文字体",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "62162b4"
        ],
        "evidence": "⚠ 未使用书法体，与 G-4 有差距",
        "pending": false
      },
      {
        "id": "CHG-0005",
        "date": "2026-10-13",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "修复 project.godot 配置项顺序、场景 load_steps、Godot 4.7.2 兼容与 main.tscn 解析错误",
        "clauses": [],
        "commits": [
          "1b66061",
          "c2fea0a",
          "cab9e4a",
          "3d64ee7"
        ],
        "evidence": "",
        "pending": false
      },
      {
        "id": "CHG-0004",
        "date": "2026-10-13",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "Godot 原型脚手架：主场景 + 玩家（移动 / 跳跃）+ 障碍物 + 相机与输入映射",
        "clauses": [],
        "commits": [
          "7ec144e",
          "01327eb",
          "ef604f4",
          "4d6bac2",
          "a36d5b7",
          "42182e1",
          "5c65ebe"
        ],
        "evidence": "",
        "pending": false
      },
      {
        "id": "CHG-0003",
        "date": "2026-10-13",
        "type": "docs",
        "area": "docs",
        "summary": "重构 README，整理项目概述、设计与开发计划",
        "clauses": [],
        "commits": [
          "e9b662b"
        ],
        "evidence": "",
        "pending": false
      },
      {
        "id": "CHG-0002",
        "date": "2026-10-12",
        "type": "docs",
        "area": "docs",
        "summary": "README 补入 UI、美术与主题制作想法",
        "clauses": [],
        "commits": [
          "dc349ce"
        ],
        "evidence": "",
        "pending": false
      },
      {
        "id": "CHG-0001",
        "date": "2026-10-10",
        "type": "feat",
        "area": "cipher-1958",
        "summary": "创建 Godot 主工程骨架（project.godot / 图标 / 编辑器配置）",
        "clauses": [],
        "commits": [
          "c227b73",
          "e1f0de6"
        ],
        "evidence": "",
        "pending": false
      },
      {
        "id": "CHG-0000",
        "date": "2026-10-09",
        "type": "docs",
        "area": "docs",
        "summary": "仓库初始化与首版 README",
        "clauses": [],
        "commits": [
          "b5e35a7",
          "fa403d8"
        ],
        "evidence": "",
        "pending": false
      }
    ],
    "unregistered": [],
    "pending": [
      {
        "id": "CHG-0021",
        "summary": "新增离线网页看板 board/index.html（数据文件驱动，双击即开）",
        "line": 57
      },
      {
        "id": "CHG-0020",
        "summary": "建立项目级功能改动台账（本文件）与登记校验脚本 tools/changelog-check.js",
        "line": 58
      },
      {
        "id": "CHG-0019",
        "summary": "README 升级为「UI 与叙事执行标准 v0.2」：废止信封界面关卡选择，新增旁白引入状态机与密信三段式内容",
        "line": 59
      }
    ],
    "errors": [],
    "warnings": [
      {
        "line": 57,
        "message": "CHG-0021 尚未提交（commit=pending）：提交后请回填 sha"
      },
      {
        "line": 58,
        "message": "CHG-0020 尚未提交（commit=pending）：提交后请回填 sha"
      },
      {
        "line": 59,
        "message": "CHG-0019 尚未提交（commit=pending）：提交后请回填 sha"
      }
    ]
  },
  "code": {
    "h5": {
      "label": "h5-demo 源码与工具",
      "files": 12,
      "lines": 4095,
      "tests": {
        "files": 4,
        "lines": 513
      },
      "tools": {
        "files": 8,
        "lines": 2681
      },
      "css": {
        "files": 2,
        "lines": 1458
      }
    },
    "godotDemo": {
      "label": "cipher-1958-demo",
      "scripts": {
        "files": 7,
        "lines": 285
      },
      "scenes": {
        "files": 7,
        "lines": 808
      }
    },
    "godotMain": {
      "label": "cipher-1958（主工程）",
      "scripts": {
        "files": 0,
        "lines": 0
      },
      "scenes": {
        "files": 0,
        "lines": 0
      }
    },
    "board": {
      "files": 4,
      "lines": 1266
    }
  },
  "checks": {
    "ran": true,
    "tests": {
      "pass": 35,
      "fail": 0,
      "ok": true
    },
    "levels": {
      "ok": true,
      "passCount": 5,
      "total": 5,
      "grid": "试射 1584 次",
      "levels": [
        {
          "name": "第一关 · 戈壁滩的呼唤",
          "pass": true,
          "shots": 1,
          "score": 1120,
          "stars": 3,
          "path": "27.5°/0.873"
        },
        {
          "name": "第二关 · 校园初建",
          "pass": true,
          "shots": 2,
          "score": 1400,
          "stars": 2,
          "path": "35°/0.873 → 15°/1"
        },
        {
          "name": "第三关 · 实验室风云",
          "pass": true,
          "shots": 1,
          "score": 1810,
          "stars": 3,
          "path": "27.5°/1"
        },
        {
          "name": "第四关 · 蘑菇云升起",
          "pass": true,
          "shots": 2,
          "score": 1960,
          "stars": 2,
          "path": "40°/1 → 35°/1"
        },
        {
          "name": "第五关 · 密信传承",
          "pass": true,
          "shots": 2,
          "score": 2500,
          "stars": 2,
          "path": "42.5°/0.936 → 42.5°/0.936"
        }
      ]
    },
    "error": null
  },
  "font": {
    "codepointsAvailable": 5823,
    "cjk": 4883,
    "charsUsed": 521,
    "charsCovered": 508,
    "missingCount": 13,
    "missingList": [
      {
        "cp": 9776,
        "char": "☰",
        "name": null
      },
      {
        "cp": 20320,
        "char": "你",
        "name": null
      },
      {
        "cp": 20869,
        "char": "内",
        "name": null
      },
      {
        "cp": 24180,
        "char": "年",
        "name": null
      },
      {
        "cp": 26408,
        "char": "木",
        "name": null
      },
      {
        "cp": 30446,
        "char": "目",
        "name": null
      },
      {
        "cp": 30952,
        "char": "磨",
        "name": null
      },
      {
        "cp": 33021,
        "char": "能",
        "name": null
      },
      {
        "cp": 34321,
        "char": "蘑",
        "name": null
      },
      {
        "cp": 37027,
        "char": "那",
        "name": null
      },
      {
        "cp": 38590,
        "char": "难",
        "name": null
      },
      {
        "cp": 40479,
        "char": "鸟",
        "name": null
      },
      {
        "cp": 128274,
        "char": null,
        "name": "U+1F512"
      }
    ],
    "generatedAt": "2026-10-14T00:39:12.789Z"
  }
};
