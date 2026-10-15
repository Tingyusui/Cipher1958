// 本文件由 tools/board-gen.js 自动生成，请勿手改。
// 人工维护的进度 / 契约状态写在 board/status.js；重新生成：node tools/board-gen.js
window.BOARD_GENERATED = {
  "generatedAt": "2026-10-15T00:51:44.912Z",
  "generatedAtLocal": "2026/10/15 08:51:44",
  "generator": "tools/board-gen.js",
  "git": {
    "totalCommits": 60,
    "firstCommitDate": "2026-10-09",
    "head": {
      "sha": "421363c",
      "date": "2026-10-15",
      "subject": "docs: 更新契约现状、登记物理实现偏离、补自检命令"
    },
    "branch": "main",
    "dirty": 3,
    "commitsLast7Days": 60,
    "byType": {
      "docs": 3,
      "feat": 32,
      "chore": 9,
      "refactor": 2,
      "ui": 1,
      "fix": 8,
      "docx": 1,
      "other": 3,
      "delete": 1
    },
    "recent": [
      {
        "sha": "421363c",
        "date": "2026-10-15",
        "subject": "docs: 更新契约现状、登记物理实现偏离、补自检命令"
      },
      {
        "sha": "3dac500",
        "date": "2026-10-15",
        "subject": "docs(cipher-1958-demo): 补原型说明文档与美术留位说明"
      },
      {
        "sha": "139d8f6",
        "date": "2026-10-15",
        "subject": "feat(cipher-1958-demo): 加无渲染自检（静态检查 / 界面冒烟 / 自动打靶）"
      },
      {
        "sha": "d7ea849",
        "date": "2026-10-15",
        "subject": "chore(cipher-1958-demo): 清掉旧脚手架与关卡选择结构"
      },
      {
        "sha": "35e09ca",
        "date": "2026-10-15",
        "subject": "feat(cipher-1958-demo): 搭起书桌 / 信封三态 / 档案 / 设置四个界面"
      },
      {
        "sha": "a1d3e69",
        "date": "2026-10-15",
        "subject": "refactor(cipher-1958-demo): 玩法层改用 Godot 内建 2D 物理并补齐弹弓关卡"
      },
      {
        "sha": "24ded9c",
        "date": "2026-10-15",
        "subject": "refactor(cipher-1958-demo): 重建全局路由 / 存档 / 程序化音效三个 autoload"
      },
      {
        "sha": "190d67b",
        "date": "2026-10-15",
        "subject": "ui(cipher-1958-demo): 接入郭沫若书法字体与统一主题"
      },
      {
        "sha": "e959799",
        "date": "2026-10-15",
        "subject": "feat(tooling): 新增 Godot 端数据一致性与无渲染自检链"
      },
      {
        "sha": "d17ff56",
        "date": "2026-10-15",
        "subject": "chore(board): 回填 CHG-0040 提交号并重跑看板数据"
      },
      {
        "sha": "c132612",
        "date": "2026-10-15",
        "subject": "chore(board): 回填迁移记录的提交号并同步看板"
      },
      {
        "sha": "b0d94b4",
        "date": "2026-10-15",
        "subject": "feat(cipher-1958-demo): 迁移存档与队首推导"
      }
    ]
  },
  "changelog": {
    "available": true,
    "ok": false,
    "counts": {
      "entries": 49,
      "exempt": 9,
      "featureCommits": 42,
      "registered": 37,
      "unregistered": 5,
      "pending": 7,
      "errors": 0,
      "warnings": 9
    },
    "entries": [
      {
        "id": "CHG-0048",
        "date": "2026-10-15",
        "type": "feat",
        "area": "board",
        "summary": "看板接入 Godot 端自检：tools/board-gen.js 现场跑原型静态自检 / 界面冒烟 / 与 H5 的数据一致性并写进 generated.js，board.js 新增对应卡片；代码规模统计把原型脚本与场景分开计数",
        "clauses": [
          "P-1",
          "P-4"
        ],
        "commits": [
          "pending"
        ],
        "evidence": "node tools/board-gen.js → 终端多出一行「Godot 自检 : 静态 64 项 · 冒烟 45 项 · 与 H5 逐值一致 357 项」，board/generated.js 的 godotChecks 字段齐全",
        "pending": true
      },
      {
        "id": "CHG-0047",
        "date": "2026-10-15",
        "type": "docs",
        "area": "cipher-1958-demo",
        "summary": "补原型说明文档：怎么跑、怎么调、代码分层、内建物理与 H5 的数值对照关系、美术位图替换位置、自检命令，以及「书法字体不进版本库、首次运行需手动拷一次」的说明",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "pending"
        ],
        "evidence": "cipher-1958-demo/README.md 与 scripts/core/fonts.gd 的候选表 / tools/godot-arena.sh 的命令行逐条对照",
        "pending": true
      },
      {
        "id": "CHG-0046",
        "date": "2026-10-15",
        "type": "fix",
        "area": "tooling",
        "summary": "修掉看板旧账里记的缺陷：设置入口指向不存在的 scenes/settings.tscn（现为 scenes/menu/settings.tscn，且由 Game.SCENES 统一登记）",
        "clauses": [],
        "commits": [
          "pending"
        ],
        "evidence": "scripts/core/game.gd 的场景表 + 静态自检里 settings.tscn 实例化通过",
        "pending": true
      },
      {
        "id": "CHG-0045",
        "date": "2026-10-15",
        "type": "feat",
        "area": "tooling",
        "summary": "新增 Godot 端自检链：tools/godot-arena.sh（静态自检 + 界面冒烟 + 5 关可通关性，可 --static / --level / --shots）、tools/godot-parity.js（与 H5 逐值比对材质/关卡布局/叙事文本/玩法常量）、scripts/debug/{test_runner,screen_smoke,auto_play,auto_play_scene}.gd，并给 tools/godot-check.sh 补上「autoload 单例名」的误报豁免",
        "clauses": [],
        "commits": [
          "3e8b5ce"
        ],
        "evidence": "node tools/godot-parity.js → 357 项逐值一致；tools/godot-arena.sh → SELFCHECK_OK 64 项 + SMOKE_OK 45 项交互 + 5/5 可通关；tools/godot-check.sh --project cipher-1958-demo → 26 脚本 0 失败",
        "pending": false
      },
      {
        "id": "CHG-0044",
        "date": "2026-10-15",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "接入郭沫若书法字体（G-4）：assets/fonts 内本地字体 + 运行时注入主题（Title / Calligraphy 两个类型变体），正文回落系统仿宋/楷体，标题、道具标签、旁白、密信标题、HUD 全部改走书法体",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "pending"
        ],
        "evidence": "tools/godot-arena.sh 的静态自检断言（字体加载成功 + 「密」字有实际宽度 + 主题变体指向书法体）",
        "pending": true
      },
      {
        "id": "CHG-0043",
        "date": "2026-10-15",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "美术留位：每处绘制都留了位图开关（背景/书桌/铺纸/木架/六种材质贴图），程序化配色集中到 scripts/art/theme_palette.gd 与材料表的 texture 字段，后期换素材不动绘制代码",
        "clauses": [
          "G-2",
          "G-3",
          "G-5"
        ],
        "commits": [
          "pending"
        ],
        "evidence": "scripts/art/{desk,backdrop,material_art}.gd 的 texture 分支 + scripts/data/materials.gd 的 texture 字段",
        "pending": true
      },
      {
        "id": "CHG-0042",
        "date": "2026-10-15",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "搭起完整可玩流程：主界面书桌（透视桌面 + 铺纸 + 视差 + 信封/公文包道具）、信封界面三态（拾起→旁白写在信封旁一次显完→密信三段式，「开始行动」一步进关）、关卡弹弓玩法（瞄准/力度环/轨迹预测/破坏得分/星级结算）、公文包档案（只收已归档 + 剧情可重读）、设置与关卡内暂停菜单",
        "clauses": [
          "M-1",
          "M-2",
          "M-3",
          "M-4",
          "M-5",
          "M-6",
          "M-7",
          "M-8",
          "M-9",
          "E-3",
          "E-6",
          "E-9",
          "E-10",
          "E-11",
          "E-14",
          "E-15",
          "E-16",
          "E-18",
          "B-1",
          "B-2",
          "B-3",
          "B-4",
          "B-5"
        ],
        "commits": [
          "pending"
        ],
        "evidence": "tools/godot-arena.sh 全绿 + scripts/debug/test_runner.gd 逐场景实例化检查（含「信封界面初始态必须是拾起」「第 1 封构件数 4」等断言）",
        "pending": true
      },
      {
        "id": "CHG-0041",
        "date": "2026-10-15",
        "type": "refactor",
        "area": "cipher-1958-demo",
        "summary": "玩法层改用 **Godot 内建 2D 物理**：删除自研求解器（engine/body.gd + physics.gd + simulation.gd），构件与投射物改为 RigidBody2D（密度→Mass、弹性/摩擦→PhysicsMaterial、120 Hz 与 H5 固定步长一致、重力 980×1.5918=1560），伤害仍在玩法层按「接触冲量÷质量 = 法向接近速度」结算",
        "clauses": [],
        "commits": [
          "pending"
        ],
        "evidence": "tools/godot-arena.sh → 静态自检 64 项 + 5 关可通关性全部通过；修复了自研引擎迁移时没有的缺陷（投射物缺 CollisionShape2D 会穿模、弹弓底座挡住小仰角出弹、物理回调里改 freeze 触发 \"flushing queries\"）",
        "pending": true
      },
      {
        "id": "CHG-0040",
        "date": "2026-10-15",
        "type": "chore",
        "area": "board",
        "summary": "回填本轮 6 条迁移记录的提交号，同步看板：cipher-1958-demo 玩法内核迁移完成度与事实类证据、风险与下一步改写",
        "clauses": [],
        "commits": [
          "c132612"
        ],
        "evidence": "node tools/changelog-check.js + node tools/board-gen.js；看板数字来自脚本现场跑出，人工自评部分按 CHG-0034~0039 的对照结论改写",
        "pending": false
      },
      {
        "id": "CHG-0039",
        "date": "2026-10-15",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "迁移存档与队首推导：save.js → core/save.gd（版本化存档、损坏回退、成绩取最好值、尝试次数累加、解锁推进、由通关记录推导队首密信，并对齐两端的落盘形态）",
        "clauses": [
          "E-2",
          "E-16",
          "E-17",
          "M-5",
          "M-6"
        ],
        "commits": [
          "b0d94b4"
        ],
        "evidence": "与 H5 逐项对照 45 行（默认存档 / 空·损坏·版本不符·字段类型异常四种读取路径 / 9 次成绩记录与解锁推进 / 落盘 / 重置）：语义完全一致；落盘 JSON 字段与数值逐一相等（Godot 侧按键名排序，H5 保持插入序）",
        "pending": false
      },
      {
        "id": "CHG-0038",
        "date": "2026-10-15",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "迁移全部游戏规则：simulation.js → engine/simulation.gd（弹弓蓄力 / 发射 / 轨迹预测 / 伤害结算 / 得分 / 胜负判定 / 星级 / 状态存取）",
        "clauses": [
          "E-2",
          "E-16",
          "E-17"
        ],
        "commits": [
          "41b0c2e"
        ],
        "evidence": "与 H5 做完整对局对照（5 关 × 装载静置 + 6 发 + 结算 + 轨迹预测 + saveState/loadState/clone 往返，共 52 项）：阶段·得分·剩余目标·摧毁计数·星级全部一致；改用 64 位标量后发射速度与轨迹逐位一致",
        "pending": false
      },
      {
        "id": "CHG-0037",
        "date": "2026-10-15",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "迁移关卡数据与校验：levels.js → data/levels.gd（5 封密信中英双语叙事、5 关构件布局、E-8 旁白红线正则、validate 结构校验与重叠检测）",
        "clauses": [
          "E-7",
          "E-8",
          "E-11",
          "E-12",
          "T-2"
        ],
        "commits": [
          "6144528"
        ],
        "evidence": "与 H5 逐行对照 156 行（世界常量 / 每关构件坐标与材质 / 中英标题·旁白·背景·任务·建议·剧情·结语 / validate 结果 / 36 条红线命中探针）：完全一致",
        "pending": false
      },
      {
        "id": "CHG-0036",
        "date": "2026-10-15",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "迁移材质表：materials.js → data/materials.gd（六种材质的密度 / 弹性 / 摩擦 / 耐久 / 伤害阈值 / 得分，以及面积·质量·伤害三个公式）",
        "clauses": [],
        "commits": [
          "d4ee287"
        ],
        "evidence": "与 H5 逐值对照 543 项（面积 / 质量 / 伤害，覆盖 4 种撞击质量 × 3 种受击质量 × 7 档速度与未知材质回退）：数值全部一致",
        "pending": false
      },
      {
        "id": "CHG-0035",
        "date": "2026-10-15",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "迁移自研 2D 物理引擎：physics.js → body.gd（刚体）+ physics.gd（世界；圆 / AABB 碰撞、顺序冲量、库仑摩擦、位置修正、撞击事件）",
        "clauses": [],
        "commits": [
          "4868341"
        ],
        "evidence": "与 H5 引擎做定步长数值对照（3 刚体 × 360 步 / 120Hz）：最终位置·速度 9 位小数一致，546 次撞击事件全对齐",
        "pending": false
      },
      {
        "id": "CHG-0034",
        "date": "2026-10-15",
        "type": "feat",
        "area": "tooling",
        "summary": "落地 Godot 4.7.2 静态检查工具 tools/godot-check.sh（两轮：逐脚本 --check-only + 带 autoload 的完整上下文加载复核），并把 H5 工具层 util.js 迁成 cipher-1958-demo/scripts/core/util.gd（含与 H5 逐位一致的 mulberry32 确定性随机、事件总线改用原生 Signal）",
        "clauses": [],
        "commits": [
          "3b8ad15"
        ],
        "evidence": "npm run godot:check → 全量脚本 0 失败（当时工程共 9 个，迁移完成后 14 个）；反例（返回类型不符）能报出文件:行号；mulberry32 在 Node 与 Godot 下用种子 19581016 / 7 逐值比对完全一致",
        "pending": false
      },
      {
        "id": "CHG-0033",
        "date": "2026-10-14",
        "type": "docs",
        "area": "docs",
        "summary": "按上一条改动修订叙事与界面契约：E-9/E-10 改为「旁白写在信封旁、一次显示完，不得弹窗与反复点击」，E-14 明确「开始行动」立即进关，新增 E-18（离开信封界面须撤净、剧情改在档案重读），并同步 5.1 / 7 / 8 / 10 / 11 章与 UI_DESIGN_BOARD",
        "clauses": [
          "E-9",
          "E-10",
          "E-14",
          "E-18"
        ],
        "commits": [
          "4961915"
        ],
        "evidence": "README 第 3 / 5 / 7 / 8 / 10 / 11 章逐条对照 + UI_DESIGN_BOARD 场景二标注",
        "pending": false
      },
      {
        "id": "CHG-0032",
        "date": "2026-10-14",
        "type": "ui",
        "area": "h5-demo",
        "summary": "旁白改为写在信封旁、一次全部显示完（去掉全屏遮罩、逐行点击与「点击任意处继续」），「开始行动」一步进入关卡并撤净信封界面，关卡剧情浮层收敛为只服务档案重读",
        "clauses": [
          "E-9",
          "E-10",
          "E-14",
          "E-18"
        ],
        "commits": [
          "4961915"
        ],
        "evidence": "npm --prefix h5-demo run verify（48 测试 + 5/5 关卡可通关）+ 浏览器实测「拾起→旁白→拆封→开始行动→关卡」与档案重读",
        "pending": false
      },
      {
        "id": "CHG-0031",
        "date": "2026-10-14",
        "type": "ui",
        "area": "h5-demo",
        "summary": "书法字体落地「只引用不内嵌」：字体栈收敛为 css/style.css 的单一 --font-calligraphy，Canvas 文字改为运行时读 CSS（NS.Util.canvasFont），三条 @font-face 按「子集→修复版→原版→楷体」逐级回退",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "5dd5a40"
        ],
        "evidence": "浏览器实测 document.fonts 仅下载 953 KB 子集、#game-canvas computed font-family 与 canvasFont() 一致且 Canvas 实渲染为书法体",
        "pending": false
      },
      {
        "id": "CHG-0030",
        "date": "2026-10-14",
        "type": "feat",
        "area": "tooling",
        "summary": "郭沫若书法字体接入：字表清单 font-charset.json（5823 码点，标注 demo 缺字并随源码自动更新）+ 字体工具链 font-repair/font-subset/font-manifest，子集 6.21 MB→931 KB",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "5dd5a40"
        ],
        "evidence": "npm --prefix h5-demo run verify（46 项测试 + 5 关可通关）+ npm --prefix h5-demo run font:check",
        "pending": false
      },
      {
        "id": "CHG-0029",
        "date": "2026-10-14",
        "type": "docs",
        "area": "docs",
        "summary": "在 UI_DESIGN_BOARD.md 标注已废止 / 已修订章节（信封界面不再是关卡选择、档案不留锁定占位），避免照旧稿实现",
        "clauses": [
          "E-1",
          "E-2",
          "B-3"
        ],
        "commits": [
          "4961915"
        ],
        "evidence": "文件顶部警示 + 场景二/三标题与要点逐条标注",
        "pending": false
      },
      {
        "id": "CHG-0028",
        "date": "2026-10-14",
        "type": "docs",
        "area": "h5-demo",
        "summary": "同步 h5-demo 的 README / ARCHITECTURE 与子工程更新日志到 v0.2 流程（三态、三段式、档案口径、自检参数）",
        "clauses": [],
        "commits": [
          "4961915"
        ],
        "evidence": "文档描述与 index.html / app.js 结构逐条对照",
        "pending": false
      },
      {
        "id": "CHG-0027",
        "date": "2026-10-14",
        "type": "docs",
        "area": "docs",
        "summary": "README §0.3 登记 H5 迁移结果，§9 登记「H5 端采用伪 3D 透视」决策与三处偏离",
        "clauses": [
          "M-1",
          "E-13"
        ],
        "commits": [
          "4961915"
        ],
        "evidence": "README 第 9 章新增「已登记偏离」表",
        "pending": false
      },
      {
        "id": "CHG-0026",
        "date": "2026-10-14",
        "type": "ui",
        "area": "h5-demo",
        "summary": "档案界面去掉未通关锁定占位、补空白档案页，结算改为「回到书桌」并在通关后自动换封",
        "clauses": [
          "B-3",
          "B-4",
          "B-5",
          "M-6",
          "E-16"
        ],
        "commits": [
          "4961915"
        ],
        "evidence": "npm --prefix h5-demo run verify + 浏览器手测（?dev=1&clear=3&screen=briefcase）",
        "pending": false
      },
      {
        "id": "CHG-0025",
        "date": "2026-10-14",
        "type": "ui",
        "area": "h5-demo",
        "summary": "主界面改为伪 3D 工作台局部特写（透视桌面 + 旧纸 + 道具厚度与投影 + 指针视差），补空信封态与文字控件墨线反馈",
        "clauses": [
          "M-1",
          "M-2",
          "M-5",
          "M-8",
          "M-9"
        ],
        "commits": [
          "4961915"
        ],
        "evidence": "浏览器截图核对（?dev=1&clear=all&screen=main）",
        "pending": false
      },
      {
        "id": "CHG-0024",
        "date": "2026-10-14",
        "type": "narrative",
        "area": "h5-demo",
        "summary": "5 封密信补齐旁白引入与三段式密信文案（历史背景 / 任务 / 行动建议），并按 5.2 重新包装全部玩家可见文案",
        "clauses": [
          "E-7",
          "E-8",
          "E-11",
          "E-12",
          "T-1",
          "T-2"
        ],
        "commits": [
          "4961915"
        ],
        "evidence": "npm --prefix h5-demo test（含旁白红线用例）",
        "pending": false
      },
      {
        "id": "CHG-0023",
        "date": "2026-10-14",
        "type": "ui",
        "area": "h5-demo",
        "summary": "信封界面由关卡选择改为「拾起 → 旁白引入 → 密信内容」三态，当前密信改由存档队首推导",
        "clauses": [
          "E-1",
          "E-2",
          "E-3",
          "E-6",
          "E-10",
          "E-15",
          "E-17"
        ],
        "commits": [
          "4961915"
        ],
        "evidence": "npm --prefix h5-demo run verify + 浏览器手测三态流转",
        "pending": false
      },
      {
        "id": "CHG-0022",
        "date": "2026-10-14",
        "type": "fix",
        "area": "tooling",
        "summary": "修正台账校验的覆盖率统计口径：免登记提交应当计入「已覆盖」而非未覆盖",
        "clauses": [],
        "commits": [
          "d5ec3d5"
        ],
        "evidence": "node tools/changelog-check.js",
        "pending": false
      },
      {
        "id": "CHG-0021",
        "date": "2026-10-14",
        "type": "feat",
        "area": "board",
        "summary": "新增离线网页看板 board/index.html（数据文件驱动，双击即开）",
        "clauses": [],
        "commits": [
          "4f06bff"
        ],
        "evidence": "open board/index.html",
        "pending": false
      },
      {
        "id": "CHG-0020",
        "date": "2026-10-14",
        "type": "docs",
        "area": "tooling",
        "summary": "建立项目级功能改动台账（本文件）与登记校验脚本 tools/changelog-check.js",
        "clauses": [],
        "commits": [
          "4f06bff"
        ],
        "evidence": "node tools/changelog-check.js",
        "pending": false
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
          "4f06bff"
        ],
        "evidence": "README 第 12 章与验收清单已同步",
        "pending": false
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
    "unregistered": [
      {
        "sha": "139d8f6",
        "date": "2026-10-15",
        "subject": "feat(cipher-1958-demo): 加无渲染自检（静态检查 / 界面冒烟 / 自动打靶）"
      },
      {
        "sha": "35e09ca",
        "date": "2026-10-15",
        "subject": "feat(cipher-1958-demo): 搭起书桌 / 信封三态 / 档案 / 设置四个界面"
      },
      {
        "sha": "a1d3e69",
        "date": "2026-10-15",
        "subject": "refactor(cipher-1958-demo): 玩法层改用 Godot 内建 2D 物理并补齐弹弓关卡"
      },
      {
        "sha": "24ded9c",
        "date": "2026-10-15",
        "subject": "refactor(cipher-1958-demo): 重建全局路由 / 存档 / 程序化音效三个 autoload"
      },
      {
        "sha": "e959799",
        "date": "2026-10-15",
        "subject": "feat(tooling): 新增 Godot 端数据一致性与无渲染自检链"
      }
    ],
    "pending": [
      {
        "id": "CHG-0041",
        "summary": "玩法层改用 **Godot 内建 2D 物理**：删除自研求解器（engine/body.gd + physics.gd + simulation.gd），构件与投射物改为 RigidBody2D（密度→Mass、弹性/摩擦→PhysicsMaterial、120 Hz 与 H5 固定步长一致、重力 980×1.5918=1560），伤害仍在玩法层按「接触冲量÷质量 = 法向接近速度」结算",
        "line": 57
      },
      {
        "id": "CHG-0042",
        "summary": "搭起完整可玩流程：主界面书桌（透视桌面 + 铺纸 + 视差 + 信封/公文包道具）、信封界面三态（拾起→旁白写在信封旁一次显完→密信三段式，「开始行动」一步进关）、关卡弹弓玩法（瞄准/力度环/轨迹预测/破坏得分/星级结算）、公文包档案（只收已归档 + 剧情可重读）、设置与关卡内暂停菜单",
        "line": 58
      },
      {
        "id": "CHG-0043",
        "summary": "美术留位：每处绘制都留了位图开关（背景/书桌/铺纸/木架/六种材质贴图），程序化配色集中到 scripts/art/theme_palette.gd 与材料表的 texture 字段，后期换素材不动绘制代码",
        "line": 59
      },
      {
        "id": "CHG-0044",
        "summary": "接入郭沫若书法字体（G-4）：assets/fonts 内本地字体 + 运行时注入主题（Title / Calligraphy 两个类型变体），正文回落系统仿宋/楷体，标题、道具标签、旁白、密信标题、HUD 全部改走书法体",
        "line": 60
      },
      {
        "id": "CHG-0046",
        "summary": "修掉看板旧账里记的缺陷：设置入口指向不存在的 scenes/settings.tscn（现为 scenes/menu/settings.tscn，且由 Game.SCENES 统一登记）",
        "line": 62
      },
      {
        "id": "CHG-0047",
        "summary": "补原型说明文档：怎么跑、怎么调、代码分层、内建物理与 H5 的数值对照关系、美术位图替换位置、自检命令，以及「书法字体不进版本库、首次运行需手动拷一次」的说明",
        "line": 63
      },
      {
        "id": "CHG-0048",
        "summary": "看板接入 Godot 端自检：tools/board-gen.js 现场跑原型静态自检 / 界面冒烟 / 与 H5 的数据一致性并写进 generated.js，board.js 新增对应卡片；代码规模统计把原型脚本与场景分开计数",
        "line": 64
      }
    ],
    "errors": [],
    "warnings": [
      {
        "line": 64,
        "message": "CHG-0048 引用的契约条款「P-1」在 README 中找不到"
      },
      {
        "line": 64,
        "message": "CHG-0048 引用的契约条款「P-4」在 README 中找不到"
      },
      {
        "line": 57,
        "message": "CHG-0041 尚未提交（commit=pending）：提交后请回填 sha"
      },
      {
        "line": 58,
        "message": "CHG-0042 尚未提交（commit=pending）：提交后请回填 sha"
      },
      {
        "line": 59,
        "message": "CHG-0043 尚未提交（commit=pending）：提交后请回填 sha"
      },
      {
        "line": 60,
        "message": "CHG-0044 尚未提交（commit=pending）：提交后请回填 sha"
      },
      {
        "line": 62,
        "message": "CHG-0046 尚未提交（commit=pending）：提交后请回填 sha"
      },
      {
        "line": 63,
        "message": "CHG-0047 尚未提交（commit=pending）：提交后请回填 sha"
      },
      {
        "line": 64,
        "message": "CHG-0048 尚未提交（commit=pending）：提交后请回填 sha"
      }
    ]
  },
  "code": {
    "h5": {
      "label": "h5-demo 源码与工具",
      "files": 12,
      "lines": 4663,
      "tests": {
        "files": 5,
        "lines": 716
      },
      "tools": {
        "files": 8,
        "lines": 2749
      },
      "css": {
        "files": 2,
        "lines": 2016
      }
    },
    "godotDemo": {
      "label": "cipher-1958-demo",
      "scripts": {
        "files": 30,
        "lines": 4714
      },
      "scenes": {
        "files": 9,
        "lines": 1274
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
      "lines": 1315
    }
  },
  "checks": {
    "ran": true,
    "tests": {
      "pass": 48,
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
          "name": "第一封密信 · 戈壁滩的呼唤",
          "pass": true,
          "shots": 1,
          "score": 1120,
          "stars": 3,
          "path": "27.5°/0.873"
        },
        {
          "name": "第二封密信 · 校园初建",
          "pass": true,
          "shots": 2,
          "score": 1400,
          "stars": 2,
          "path": "35°/0.873 → 15°/1"
        },
        {
          "name": "第三封密信 · 实验室风云",
          "pass": true,
          "shots": 1,
          "score": 1810,
          "stars": 3,
          "path": "27.5°/1"
        },
        {
          "name": "第四封密信 · 蘑菇云升起",
          "pass": true,
          "shots": 2,
          "score": 1960,
          "stars": 2,
          "path": "40°/1 → 35°/1"
        },
        {
          "name": "第五封密信 · 密信传承",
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
  "godotChecks": {
    "ran": true,
    "static": {
      "ok": true,
      "count": 64,
      "errors": 0
    },
    "smoke": {
      "ok": true,
      "count": 45,
      "errors": 0
    },
    "parity": {
      "ok": true,
      "count": 357
    },
    "error": null
  },
  "font": {
    "codepointsAvailable": 5823,
    "cjk": 4883,
    "charsUsed": 742,
    "charsCovered": 726,
    "missingCount": 16,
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
        "cp": 21738,
        "char": "哪",
        "name": null
      },
      {
        "cp": 24180,
        "char": "年",
        "name": null
      },
      {
        "cp": 25343,
        "char": "拿",
        "name": null
      },
      {
        "cp": 25423,
        "char": "捏",
        "name": null
      },
      {
        "cp": 26408,
        "char": "木",
        "name": null
      },
      {
        "cp": 27877,
        "char": "泥",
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
        "cp": 38476,
        "char": "陌",
        "name": null
      },
      {
        "cp": 38590,
        "char": "难",
        "name": null
      }
    ],
    "generatedAt": "2026-10-14T15:27:01.109Z"
  }
};
