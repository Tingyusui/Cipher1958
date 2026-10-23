/**
 * 看板 · 人工维护部分
 *
 * 这里写「脚本算不出来」的东西：模块进度自评、契约达标判断、阶段路线、风险、下一步。
 * 机器能算的（git 实况、台账统计、自检结果、代码规模）由 tools/board-gen.js 写进 generated.js。
 *
 * 维护约定：
 *   - 改完任何一处进度/契约状态，顺手更新 meta.updatedAt；
 *   - 功能改动同时要在根目录 CHANGELOG.md 登记（node tools/changelog-check.js 会检查）；
 *   - 状态取值见下方 LEGEND，不要自己造词。
 */

window.BOARD_STATUS = {
  meta: {
    title: '密信·1958',
    subtitle: 'A Secret Letter from the Gobi',
    standard: 'README.md · UI 与叙事执行标准 v0.2',
    standardNote: '两个工程必须实现同一份视觉与交互契约：Godot 主工程 cipher-1958/ 与 H5 原型 h5-demo/',
    updatedAt: '2026-10-22',
    generatedNote: '本页数字分两类：① 人工自评（模块进度、契约状态、风险）来自本文件；② 事实类（git、台账、测试、关卡验证）由 node tools/board-gen.js 现场跑出来。',
  },

  headline: 'H5 端已按 v0.2 完成 UI / 叙事迁移：信封三态（拾起 → 旁白写在信封旁、一次显示完 → 密信三段式，「开始行动」一步进关）、伪 3D 书桌、档案去占位，并补上叙事与界面契约的自动校验。Godot 原型侧已完成整体返工：改用 Godot 内建 2D 物理、补齐主界面书桌 / 信封 P1→P2→P3 / 关卡弹弓玩法 / 公文包档案 / 设置与暂停菜单，P3 信纸按 PDF 手稿重制为暗色皮革上的竖版撕裂信纸（标题与正文同时渐显、火漆「开始行动」压下缘），公文包档案按 P4 手稿与侧视参考图重制为停在桌右的打开公文包与包内斜叠夹页（包口前景压住夹子下缘、悬停暖光呼吸、点击抽信转场、合上推回），接入书法字体并留下美术位图替换接口，自带无渲染自检（静态 75 项 + 界面冒烟 104 项 + 导航 13 项 + 5 关可通关性）与和 H5 的 358 项逐值比对；H5 65 项单测 + 5/5 关卡。2026-10-18 完成字体补字 v3：16 个缺字逐字重做（捏 = 独立扌 + 呈、能 = 熊去四点底、那 = 挪 + 41 点曲线、难 = 焦隹 0.62 + shearY 错切；内/陌 回退 v3），1.20 MB 子集入库，两端新机器开箱即有书法体，font:audit → H5 647/647 + Godot 628/628。当前的空白：主工程 cipher-1958/ 尚未开工；两端物理实现不同源（手感一致、落点不逐像素相同，已在 README §9.1 登记）。',

  legend: [
    { key: 'done', label: '已达标', note: '契约条款已满足，或已有可复现证据' },
    { key: 'partial', label: '部分达标', note: '方向对但有明确缺口，缺口写在说明里' },
    { key: 'todo', label: '未达标', note: '尚未实现，或与契约直接冲突' },
    { key: 'unchecked', label: '待核查', note: '还没人逐条核对过，不代表没问题' },
  ],

  // ------------------------------------------------------------ 模块泳道
  streams: [
    {
      id: 'h5-core',
      name: 'H5 玩法内核',
      weight: 25,
      progress: 95,
      status: '主体完成',
      facts: [
        '自研 2D 物理引擎（圆形 / AABB、顺序冲量、摩擦、撞击事件），运行时零依赖',
        '5 个关卡全部通过「角度 × 力度」网格搜索验证：都能在限定投掷机会内通关',
        '65 项单元测试通过：物理 / 关卡模拟（含「目标全碎立即结算」时序回归）/ 关卡数据 / 存档 / 叙事契约 / 界面文本守卫 / 字体补字与两端覆盖审计',
        '音画全部代码生成：仓库内无图片、无音频文件；BGM 为中科大校歌《永恒的东风》',
        'dist/ 可交付包 1.0.0 已构建（含 1.20 MB 字体子集与 SHA-256 清单）',
      ],
      evidence: ['npm test → 65 通过 / 0 失败', 'npm run check:levels → 5/5 可通关', 'npm run font:audit → H5 647/647 + Godot 628/628'],
      next: ['（可选）把叙事与界面契约校验接入 CI，避免下次迭代再漂移'],
    },
    {
      id: 'h5-ui',
      name: 'H5 界面与叙事契约（v0.2）',
      weight: 20,
      progress: 90,
      status: '主体完成',
      facts: [
        '信封界面已是三态状态机：拾起（PICKUP）→ 旁白引入（NARRATION）→ 密信内容（LETTER），无关卡索引 / 翻页 / 页码 / 锁定占位',
        '当前密信由存档队首推导（Save.queueHead()：尚未通关的下一封），通关回书桌即自动换封（E-2 / E-16 / E-17）',
        '旁白不弹窗：信还封着留在画面里，整段旁白写在它旁边一次显示完，只留一个「拆封」入口；配低沉弦乐与纸张摩擦音效（E-6 ~ E-10）',
        '密信内容为三段式：历史背景 / 任务 / 行动建议，逐行显现、点击立即显示全文、页尾「开始行动」一步进关（E-11 ~ E-15 / E-18）；H5 尚未同步新版 E-13 / E-14（暗色皮革 + 竖版信纸 + 同时渐显）',
        '档案只收已归档的密信（含星级 / 最佳成效），未归档完全不出现；一封都没有时是空白档案页 +「档案尚未归档」（B-1 ~ B-6 / M-6）；剧情重读浮层带「任务回忆」入口，可重进对应关卡；P4 的侧视公文包画面与抽信转场尚未同步（B-7 / B-8）',
        '全部送达后桌上信封呈空信封态（封口敞开、无印章），点击提示「密信已全部送达」，不报错（M-5）',
        '主界面为伪 3D 工作台局部特写：透视桌面 + 铺纸 + 道具厚度与落地投影 + 指针视差；文字控件有毛笔下划线与点击墨迹（M-1 ~ M-9）',
        '文案按 5.2 全量包装，并有文本守卫测试拦截「关卡 / 得分 / 解锁 / 通关」等工程化措辞（E-12 / T-1 / T-2）',
      ],
      evidence: [
        'h5-demo/js/ui/app.js · EnvelopeScreen 三态 + Save.queueHead 队首推导',
        'npm --prefix h5-demo run verify → 65 测试 + 5/5 可通关',
        '浏览器手测：?dev=1&screen=letter / narration / briefcase、?dev=1&clear=all&screen=main',
      ],
      next: [
        '把同一份契约搬进主工程 cipher-1958/（真 3D 书桌 + 信封浮起 / 拆封），才算真正兑现「两工程行为一致」',
        '先同步 H5 的 P1→P2 连续镜头与新版 P2，再做史料口径人工复核（README §9 待定项）',
      ],
    },
    {
      id: 'godot-main',
      name: 'Godot 主工程 cipher-1958',
      weight: 25,
      progress: 5,
      status: '未开工',
      facts: [
        '仓库内只有 project.godot 与图标：没有任何 scenes / scripts',
        '工程配置就绪：Godot 4.7、Forward Plus、Jolt Physics、1280×720 canvas_items 拉伸',
        '这是 README 第 8 章「阶段一：基础框架」的落地目标',
      ],
      evidence: ['cipher-1958/ 下 .gd 与 .tscn 文件数均为 0'],
      next: ['按 v0.2 搭主界面（真 3D 工作台）与信封界面状态机', '对齐手稿的浮起 / 拆封流转与三段式密信'],
    },
    {
      id: 'godot-demo',
      name: 'Godot 原型 cipher-1958-demo',
      weight: 10,
      progress: 92,
      status: '玩法与界面均已按 v0.2 落地',
      facts: [
        '39 个脚本 + 12 个场景：完整可玩流程（主界面书桌 → 信封浮起 / 拆封 → 关卡弹弓玩法 → 公文包档案 → 设置 / 关卡内暂停菜单），自己就能从头玩到尾',
        '**物理改用 Godot 内建 2D 引擎**（RigidBody2D / StaticBody2D）：自研求解器已删除，密度→Mass、弹性 / 摩擦→PhysicsMaterial、120 Hz 与 H5 固定步长一致、重力 980×1.5918=1560；伤害仍在玩法层按「接触冲量 ÷ 质量 = 法向接近速度」结算',
        '数据与 H5 逐值对齐：node tools/godot-parity.js → 358 项（六种材质、五关构件布局、中英双语叙事文本、玩法常量）完全一致',
        '自带无渲染自检：tools/godot-arena.sh 跑静态自检（75 项：字体与主题书法变体 / 关卡数据与 E-8 旁白红线 / 材质公式 / 逐场景实例化 / 物理行为探针（满力平射钢板验证重钢材不被掀翻且撞击反馈不被吞）/ 结算时序探针（目标全碎立即判胜；最后一发等全场静止才判负、60 秒超时兜底）/ 世界边界探针（满力斜射不出界））+ 界面冒烟（104 项：真的点一遍道具、走完浮起 / 拆封 / P3 渐显、P4 夹页悬停与抽信 / 合上推回、拉滑块、暂停与结算）+ 端到端导航（13 项：真实走 Game.goto 切场景，关卡 → 书桌 → 信封 → 书桌 → 档案抽信 →「任务回忆」→ 对应关卡）+ 5 关可通关性（每关参考路径一次达成）',
        '书法字体已接入（G-4）：两端首选 1.20 MB 的 subset.ttf（进版本库，H5+Godot 会渲染的字都覆盖，含 16 个拼合补字），运行时注入主题的 Title / Calligraphy 变体，正文回落系统仿宋 / 楷体',
        '美术留位：背景、书桌、铺纸、木架、六种材质贴图都留了「填路径即替换」的开关，程序化配色集中在 scripts/art/theme_palette.gd',
        '框架界面美术已接入位图（CHG-0064~0070、CHG-0091~0094，公文包底图来自用户提供的侧视参考图）：书桌背景、火漆信封 / 空信封、压印「档案」公文包、撕裂信纸、回纹长信纸、皮革内衬、毛边纸条按钮、铜钱 / 玉珠滑杆抓钮、P3 竖版信纸、P4 打开公文包 / 包口前景 / 档案夹共 14 张，由 tools/asset_prep.py 管线去水印 / 抠透明 / 裁剪 / 预缩；P3 另有自绘火漆按钮（`wax_button.gd`）；截图（scenes/debug/screen_shot.tscn）逐屏复核，P4 档案另有 05 / 05b / 05c / 06 四帧',
        '信封开场已按 PDF 手稿走到 P3：P1 书桌 → P2 暗底信封特写 → 压暗 / 上掀 / 白屏 → 暗色皮革上的竖版撕裂信纸；白屏退去后标题与三段正文同时渐显，点击信纸立即显示全文，火漆「开始行动」与信纸分层、压在下缘一步进关（CHG-0089 / CHG-0091）',
        '公文包档案按 P4 手稿与侧视参考图重制：打开的公文包停在书桌右侧、包盖立起，已通关密信以档案夹插在包内斜向层叠（3/4/5 封自适应步距，包口前景压住夹子下缘）；悬停时夹子抽出并沿轮廓亮起与信封同款的暖光呼吸，点击后按 P2 → P3 的节拍转场，信纸从夹子位置抽出飞至中央，合上后夹子推回，另盖「已完成」印章并保留「任务回忆」（CHG-0092 ~ CHG-0094）',
        'GDScript 侧刻意保持短小：碰撞 / 堆叠 / 坍塌全部交给引擎，玩法层只写瞄准、结算、记分与胜负',
        '已修掉旧账里的设置入口缺陷（scenes/menu/settings.tscn，统一由 Game.SCENES 登记）',
      ],
      evidence: [
        'macOS（2026-10-23）：npm run godot:verify → SELFCHECK_OK 75 项 + SMOKE_OK 104 项 + NAV_OK 13 项 + 5/5 关可通关（含 P3 渐显前不可见、火漆禁用、P4 夹页悬停暖光 / 抽信转场 / 推回与空白档案页）',
        'Windows + Godot 4.7.2（2026-10-15 复跑）：SMOKE_OK 49 项 + NAV_OK 12 项 + 5/5 关可通关且全部一次达成；当时静态 73/75 的两项是「本机没放字体」，子集入库后不再依赖手动拷字体（macOS 2026-10-18 复跑 75/75）',
        'node tools/godot-parity.js → 358 项逐值一致（两端同源数据，与操作系统无关）',
        'tools/godot-check.sh → 39 个脚本 0 失败（第一轮 16 个只因裸上下文认不到 autoload 名，交第二轮带 autoload 复核通过）',
        'npm --prefix h5-demo run font:audit → H5 647/647 + Godot 628/628 个会渲染字符全覆盖；字体子集 1128 码点 / 1129 字形 / 1.20 MB',
      ],
      next: [
        '改文案后跑 npm --prefix h5-demo run font:all（compose→subset→manifest→audit），把两端 subset.ttf 同步成同一份；font:audit 会把缺字打印到文件:行',
        '真机手测一遍触屏拖拽手感与帧率（无渲染自检覆盖不到输入层）',
        '把机关（可滚动的玻璃球、连锁坍塌）调到与 H5 同等难度：5 关全部能一发达成（第 5 关钢板变重、木头变脆、校徽减重后用 45°/0.9 一发放倒木架）',
        '关卡内场景与六种材质贴图仍是程序化绘制，未接位图（框架界面已接，见上）',
        '第 5 关的新参考路径（钢材加重 + 木板变脆 + 校徽减重后重搜的 45°/0.9 一发）尚未在 macOS 上复跑：跨平台落点差异的老问题要在另一台机器上重新确认',
      ],
    },
    {
      id: 'art',
      name: '美术与素材',
      weight: 10,
      progress: 60,
      status: '进行中',
      facts: [
        '5 张概念设计图在 vibe_images/：主界面 / 信封 / 公文包 / 设置 / 关卡内',
        'H5 全部美术由代码绘制（CSS 3D 透视桌面、渐变、纹理、破损裂纹），没有位图素材',
        '主界面已按效果图重排：桌上铺旧纸、标题居中、道具落在下半部并带常驻标签',
        '郭沫若书法字体已接入 H5，并抽出 1.20 MB 子集（进版本库）；原字体缺的 16 个 demo 用字已用同款字体部件拼合补入，H5 742/742 全覆盖',
        '字体为「只引用、不内嵌」：@font-face + url() 外链，字体栈只在 css/style.css 定义一处，Canvas 文字运行时读 CSS（NS.Util.canvasFont），换字体只需替换文件 + 改一个变量、不动 JS',
        '字表清单 assets/font-charset.json 记录可用 5839 码点（CJK 4898），可用 node tools/font-manifest.js --query / --explain 查字，npm run font:audit 审计两端缺字',
        'Godot 端框架界面（主界面 / 信封三态 / 档案 / 设置）已全面接入 AI 生成位图：assets/art 十张（背景 / 道具 / 面板 / 按钮 / 滑杆），按钮走主题统一毛边纸条；关卡内美术仍是程序化绘制',
      ],
      evidence: ['npm --prefix h5-demo run font:audit（H5 647/647 + Godot 628/628）', 'Godot 端 user://screen_shots/ 七张现场截图（scenes/debug/screen_shot.tscn 现场拍摄）'],
      next: ['文案新增生僻字时先跑 font:audit，能拼则补进 font-compose.spec.js，不能拼再改文案', '关卡内美术是否引入 AI 生成素材（框架界面已引入）'],
    },
    {
      id: 'docs',
      name: '文档与执行标准',
      weight: 5,
      progress: 90,
      status: '进行中',
      facts: [
        'README.md 已升级为 UI 与叙事执行标准 v0.2：含规范性用语、验收清单、开发计划、偏离登记',
        'README §0.3 已登记 H5 迁移完成、§9 已登记「H5 端采用伪 3D 透视」决策与三处偏离',
        'UI_DESIGN_BOARD.md 已按 v0.2 标注废止 / 修订章节（信封界面不再是关卡选择、档案不留锁定占位）',
        'h5-demo 三份文档齐全：ARCHITECTURE / LEVEL_DESIGN / FONT，并已同步到三态与三段式流程',
        '待定：史料口径复核、设置项清单；H5 尚未同步 P1→P3 连续镜头与新版画面（README §9 已登记）',
      ],
      evidence: ['README 第 9 章「待定与偏离登记」：P1→P2 与 P3 均已拍定并落地，H5 同步待跟进'],
      next: ['把 H5 的 P1→P2 连续镜头与新版 P2 / P3 同步过去', '复核密信「历史背景」的史料口径'],
    },
    {
      id: 'tracking',
      name: '工程与改动追踪',
      weight: 5,
      progress: 70,
      status: '进行中',
      facts: [
        '功能改动台账 CHANGELOG.md：已回填历史并覆盖到当前，未登记的功能类提交为 0',
        '校验脚本 tools/changelog-check.js：查未登记提交、pending 回填、sha 是否真实存在、条款号是否存在；发现未登记的功能改动会以退出码 1 失败（已用反面用例验证）',
        '本看板 board/ 与数据生成器 tools/board-gen.js：自检结果现场跑、不抄文档',
        'Godot 校验工具链已跨平台：tools/godot-bin.sh 统一解析 Godot 位置（$GODOT_BIN → 仓库根 .godot-bin（不入库）→ PATH → macOS .app），godot-check.sh 去掉 BSD stat 与「退出码恒为 0」两条 macOS 假设，board-gen.js 不再用 shell 拼带空格的可执行路径',
        '尚无 CI：校验依赖本地手动运行，容易漂移',
      ],
      evidence: ['node tools/changelog-check.js → 63 / 63 功能类提交全部已登记，待回填 0（2026-10-23）', 'Windows + Godot 4.7.2 复跑：godot-check 33 脚本 0 失败 / 冒烟 49 项 / 端到端导航 12 项 / 5 关可通关 / parity 358 项 / h5 单测 65 项'],
      next: ['（可选）接入提交前钩子或 CI', '每次功能改动后重跑 node tools/board-gen.js 刷新本页'],
    },
  ],

  // ------------------------------------------------------------ v0.2 迁移清单（README §0.3）
  migration: {
    title: 'v0.2 迁移清单（README §0.3 要求清除的结构）',
    source: 'README.md §0.3 现状与差距对照表',
    items: [
      { action: '删除关卡索引 index 与上一封 / 下一封翻页，改为只取当前队首密信', clauses: 'E-1,E-2', status: 'done', where: 'h5: app.js EnvelopeScreen 三态 + Save.queueHead；Godot: scripts/ui/envelope_screen.gd 三态 + Save.queue_head()' },
      { action: '删除页码指示（1 / 5）', clauses: 'E-1', status: 'done', where: 'h5: index.html 已无 page-indicator；Godot 原型：level_select 场景已整体删除，信封界面（scenes/menu/envelope.tscn）无页码控件' },
      { action: '删除未解锁关卡的锁定占位记录', clauses: 'E-1,E-2', status: 'done', where: 'h5: 信封界面与档案界面均无锁定占位；Godot 原型: scripts/ui/archive_screen.gd 只列已归档的密信' },
      { action: '通关星级 / 最佳分记录行移出信封界面，归入公文包档案', clauses: 'B-4', status: 'done', where: 'h5: 档案每份含星级与最佳成效；信封界面不再显示' },
      { action: '信封界面按 PDF 手稿重制：P1 连续浮起 → P2 暗底信封特写 → 拆封 → P3 信纸（旧「旁白 → 密信」两段式作废）', clauses: 'E-3,E-6,E-7,E-8,E-9,E-10', status: 'partial', where: 'Godot 原型已改（scenes/menu/envelope.tscn + scripts/ui/envelope_screen.gd 的 sealed/opening/letter 态，CHG-0089；P3 皮革信纸 CHG-0091）；H5 未同步' },
      { action: '删除独立旁白段落与「拆封」按钮；narration 文案不再展示，暂留作 P3 素材', clauses: 'E-9,E-10', status: 'partial', where: 'Godot 原型已删除旁白状态（CHG-0089）；H5 仍为旧三态，待同步（README §9 已登记）；levels.gd 的红线校验保留' },
      { action: '点信封后连续浮起进 P2，不再硬切；点 P2 后依序压暗 / 上掀 / 白屏起场，「开始行动」一步进关', clauses: 'E-6,E-7,E-14,E-18', status: 'partial', where: 'Godot 原型：main_menu.gd 的 _lift_envelope + envelope_screen.gd 的拆封序列，P3 同时渐显与火漆「开始行动」已接通（CHG-0091）；H5 未同步' },
      { action: '密信内容补齐三块：历史背景 / 实体任务 / 可执行策略提示', clauses: 'E-11,E-12', status: 'done', where: 'h5: levels.js 的 background / mission / strategy + 单元测试强制' },
    ],
  },

  // ------------------------------------------------------------ 契约达标矩阵
  contract: {
    note: '逐条对照 README 的硬性条款。状态为人工判断；标「待核查」的是还没人逐条核对过的条目，不等于合规。H5 与 Godot 两端状态不一致时，在说明里写清是哪一端。',
    groups: [
      {
        id: 'M',
        title: '第 2 章 · 主界面',
        clauses: [
          { id: 'M-1', status: 'partial', note: 'H5 已用伪 3D 透视实现工作台局部特写：透视桌面、铺纸、道具厚度与落地投影、桌沿四边出画、指针视差；Godot 原型已按定稿摄影稿重绘，指针微视差 + 点信封时连续浮起放大成 P2（CHG-0089）、点公文包时镜头推近（CHG-0085~0088）；真 3D 只在 Godot 主工程考虑，偏离已在 README §9 登记' },
          { id: 'M-2', status: 'done', note: '左信封、右公文包（双铜扣 + 压印「档案」），构图左右平衡，标签常驻在纸面上' },
          { id: 'M-3', status: 'done', note: '主界面无关卡列表 / 章节网格' },
          { id: 'M-4', status: 'done', note: 'H5 已删掉常驻玩法提示，画面只剩标题、两件道具、道具标签、设置 / 退出' },
          { id: 'M-5', status: 'done', note: '全部送达后信封封口敞开、无印章，点击提示「密信已全部送达」，不报错' },
          { id: 'M-6', status: 'done', note: '无任何归档时公文包仍可打开，内页是一张空白档案页 +「档案尚未归档」' },
          { id: 'M-7', status: 'done', note: '两端标题均为郭沫若书法体（Godot 侧由运行时注入主题的 Title 变体提供）' },
          { id: 'M-8', status: 'done', note: 'Godot 原型已按定稿改为右上角齿轮：悬停暖光 + ±2.9° 微转，点击进设置（CHG-0086）；H5 仍是旧版右下角设置 / 退出纸条布局，待跟进（README 第 71 行）' },
          { id: 'M-9', status: 'done', note: '定稿首页无常驻文字控件：Godot 原型的齿轮、信封、公文包均接手型光标与暖光悬停（道具带亮度呼吸，CHG-0086~0089）；信封点击改为浮起进 P2，公文包仍推近；H5 仍为文字毛笔下划线 / CSS 圈选近似，待跟进' },
        ],
      },
      {
        id: 'E',
        title: '第 3 章 · 信封界面',
        clauses: [
          { id: 'E-1', status: 'done', note: '两端都已清除翻页箭头、页码、关卡列表与锁定占位：Godot 原型的 level_select 场景已删除，信封界面只有一封密信' },
          { id: 'E-2', status: 'done', note: '只展示存档队首那一封（Save.queueHead：尚未通关的下一封），不再自己记关卡号' },
          { id: 'E-3', status: 'done', note: 'P2 为暗底信封特写（envelope_closeup.png）：信封居中、火漆为焦点；信封常亮呼吸 + 边缘微光作唯一可点击提示（CHG-0089）' },
          { id: 'E-6', status: 'done', note: '点击 P2 后依序：压暗、换封口上掀的摄影稿（封泥碎裂）、短暂变暗、白屏；不是硬切到信纸（CHG-0089）' },
          { id: 'E-7', status: 'done', note: '白屏起场后才显示信纸与正文，白屏退去前正文不可见（CHG-0089）' },
          { id: 'E-8', status: 'done', note: 'P2 全程无常驻文字、弹窗与「点击任意处继续」，唯一提示是信封呼吸微光；旧旁白红线校验仍保留在 levels.gd（CHG-0089）' },
          { id: 'E-9', status: 'partial', note: 'Godot 原型已删除「信封旁旁白 + 拆封按钮」界面；H5 仍为旧三态，待同步（README §9 已登记）' },
          { id: 'E-10', status: 'done', note: 'narration 文案不再在界面展示，暂留作 P3 重制素材；若复用仍受五条红线正则约束（CHG-0089）' },
          { id: 'E-11', status: 'done', note: '三段式齐全：历史背景 / 任务 / 行动建议，且由 Levels.validate() 强制' },
          { id: 'E-12', status: 'done', note: '三段措辞已按 5.2 包装，并有界面文本守卫测试' },
          { id: 'E-13', status: 'partial', note: 'Godot 端已按手稿重制：暗色皮革 + 径向暗角上的竖版撕裂 / 卷角信纸，标题书法体、正文在信纸内滚动且不压火漆按钮（CHG-0091）；H5 仍是旧版撕裂位图 + clip-path 近似（已在 §9 登记）' },
          { id: 'E-14', status: 'partial', note: 'Godot 端白屏退去后标题与三段正文同时渐显，点击信纸立即显示全文，页尾火漆「开始行动」（与信纸分层、压下缘）一步进入关卡（CHG-0091）；H5 仍为逐行显现，待同步' },
          { id: 'E-15', status: 'done', note: '密信页只回退到主界面，不回退到关卡选择' },
          { id: 'E-16', status: 'done', note: '通关结算改为「回到书桌」；回主界面时桌上信封自动换成下一封（浏览器实测）' },
          { id: 'E-17', status: 'done', note: '进度落在 localStorage 存档（版本化、损坏回退），队首由完成记录推导并有单元测试' },
          { id: 'E-18', status: 'done', note: '「开始行动」前撤下信纸、信封与过渡层，信封界面回到 sealed 态；关卡剧情改在档案重读（浏览器实测）' },
        ],
      },
      {
        id: 'B',
        title: '第 4 章 · 公文包与其余界面',
        clauses: [
          { id: 'B-1', status: 'done', note: '档案为多文件形式，每封已归档的密信一份，含星级 / 最佳成效' },
          { id: 'B-2', status: 'done', note: '点击已归档档案可重读该封密信的剧情与结语' },
          { id: 'B-3', status: 'done', note: '未通关的密信完全不出现在档案里，没有锁定占位' },
          { id: 'B-4', status: 'done', note: '星级与最佳成效落在档案；信封界面不再承担该职责' },
          { id: 'B-5', status: 'done', note: 'Godot 原型：悬停时夹子从层叠中抽出并沿轮廓亮起呼吸暖光，移开推回；点击抽信、合上后推回原位。H5 仍是 hover 位移近似，待按 P4 同步' },
          { id: 'B-6', status: 'done', note: '剧情重读页「下一页 / 合上」下方正中有「任务回忆」按钮，可重进该封密信对应的关卡；Godot 侧由端到端导航 13 项验过' },
          { id: 'B-7', status: 'partial', note: 'Godot 原型已按 P4 手稿与侧视参考图重制：打开的公文包停在书桌右侧、包盖立起，档案夹抽出后在桌面斜向层叠，悬停暖光呼吸与信封同款，无归档时仍是空白档案页；H5 仍是旧版档案列表，待同步' },
          { id: 'B-8', status: 'partial', note: 'Godot 原型：点档案后压暗 → 换场 → 提亮 → 白屏 → 信纸与正文渐显，信纸由夹子位置抽出飞至中央，合上后夹子推回原位；H5 待同步' },
        ],
      },
      {
        id: 'G',
        title: '第 1 章 · 全局约束',
        clauses: [
          { id: 'G-1', status: 'done', note: '1958 年与两弹一星贯穿文案；BGM 用中科大校歌《永恒的东风》' },
          { id: 'G-3', status: 'done', note: '米黄 / 棕 / 墨色暖色系，与 UI_DESIGN_BOARD.md 色彩规范一致' },
          { id: 'G-4', status: 'done', note: '两端首选同一份 1.20 MB 的 subset.ttf（已入库）：标题 / 旁白 / 标签走书法体，正文回落系统仿宋 / 楷体；Godot 侧由 C1958Fonts 运行时加载并注入主题，并显式注册 Title / Calligraphy 类型变体（CHG-0090，未注册时 Godot 4.7 会静默回退正文字体）。原字体缺的 16 个 demo 用字已由 font-compose 补入（v3：优先独立轮廓，那=挪+41点曲线、难=焦隹+错切、内/陌 回退 v3；捏/能等不再有裁切痕），H5 742/742 全覆盖，font:audit 审计 H5 647/647 + Godot 628/628。新机器 clone 下来无需手动拷字体，静态自检 75/75' },
          { id: 'G-5', status: 'partial', note: 'Godot 框架界面已全面位图化（旧纸 / 皮革 / 木桌的照片级材质，CHG-0064~0070）；H5 与关卡内仍为代码绘制的纸质质感；个别控件 hover 态仍需逐屏复核' },
          { id: 'G-6', status: 'done', note: '信封 = 开始游戏逻辑的唯一入口（不再选关）；公文包 = 已归档叙事的唯一回顾入口' },
          { id: 'G-7', status: 'partial', note: 'H5 侧已有文本守卫（i18n 全量扫描 + 界面结构检查）；Godot 端与美术内文案未核' },
        ],
      },
      {
        id: 'T',
        title: '第 5 章 · 文案与叙事规范',
        clauses: [
          { id: 'T-1', status: 'done', note: 'H5 玩家可见文案已按 5.2 包装，并有测试拦截「关卡 / 得分 / 解锁 / 通关 / 系统 / 进度条 / 加载中」等词' },
          { id: 'T-2', status: 'done', note: '行动建议均为可执行条目（角度 / 力度 / 瞄准点 / 连锁顺序），由 Levels.validate() 与单元测试强制' },
        ],
      },
    ],
  },

  // ------------------------------------------------------------ 阶段路线（README §8）
  phases: [
    {
      id: 'p1',
      title: '阶段一 · 基础框架',
      items: [
        { name: '主页面：工作台与道具布局（M-1 ~ M-4）', status: 'done', note: 'H5 已用伪 3D 透视实现；Godot 主工程未开工' },
        { name: '进入游戏 / 设置 / 退出 UI（M-7 ~ M-9）', status: 'done', note: 'H5 已可用，文字控件补了墨线反馈' },
        { name: '信封界面：队首密信读取与存档队首计算（E-2 / E-17）', status: 'done', note: 'H5 由 Save.queueHead 推导队首，有单元测试' },
        { name: '拆封流程：P2 特写 + 压暗上掀 + 白屏到信纸（E-3、E-6 ~ E-10）', status: 'partial', note: 'Godot 原型已按手稿重制，P3 皮革信纸完成（CHG-0089 / CHG-0091）；H5 仍为旧旁白三态，待同步' },
        { name: '密信三段式布局（E-11 ~ E-15）', status: 'done', note: 'H5 已实现并由数据校验强制；Godot 原型由 data/levels.gd 的 validate() + 静态自检强制' },
        { name: '关卡内基础 UI 与第一个 Demo 关卡', status: 'done', note: 'H5 已有 HUD、暂停菜单与 5 个关卡' },
      ],
    },
    {
      id: 'p2',
      title: '阶段二 · 核心玩法',
      items: [
        { name: '可拉动的弹弓、可抛出的校徽、可摧毁的障碍、可命中并反馈的目标', status: 'done', note: 'H5 已实现，且关卡可通关性可自动验证' },
        { name: '物理碰撞、积分系统、获胜结算（按 5.2 包装显示）', status: 'done', note: '结算用「战果 / 任务达成 / 收到下一封密信」措辞，未出现工程词汇' },
        { name: 'Godot 端玩法内核实现', status: 'doing', note: '原型已改用 Godot 内建 2D 物理跑通完整弹弓玩法（弹弓 / 校徽 / 可摧毁构件 / 目标反馈 / 计分 / 结算），5 关在 macOS 与 Windows 上都能一发达成（第 5 关 Windows 侧为 45°/0.9 一发 2930）；主工程 cipher-1958/ 仍是 0 脚本 0 场景' },
      ],
    },
    {
      id: 'p3',
      title: '阶段三 · 叙事系统',
      items: [
        { name: '关卡结束的读信界面与档案重读（支持跳过）', status: 'done', note: 'H5 档案重读浮层 + 跳过 / 关闭按钮；进入关卡不再插播（E-18）' },
        { name: '文案撰写（密信三段式 / 结语 / P3 素材）', status: 'doing', note: 'H5 五封密信的三段式已完成初稿；旁白不再在界面展示，留作 P3 素材；终稿与史料口径待人工复核' },
        { name: '公文包档案归档（B-1 ~ B-8）', status: 'doing', note: 'H5 已去占位、补空档案页；Godot 原型已按 P4 重制画面与抽信转场，H5 待同步' },
      ],
    },
  ],

  // ------------------------------------------------------------ 风险与偏离
  risks: [
    { level: 'mid', text: '两个工程的界面与叙事都已按 v0.2 落地，但**物理实现不同源**：H5 是自研求解器、Godot 用引擎内建物理，肉眼与手感一致、落点不会逐像素相同。数据与叙事仍由 tools/godot-parity.js 逐值守住，做法差异需在 README §9.1 登记。' },
    { level: 'high', text: 'Godot 主工程零代码，阶段一的真 3D 工作台是整个项目工期与风险的最大不确定项。' },
    { level: 'mid', text: 'Godot 原型的输入层（触屏拖拽手感、指针捕获）与真机帧率尚未手测：无渲染自检只覆盖了物理与流程。' },
    { level: 'mid', text: 'H5 端已拍定伪 3D 透视并登记为偏离；若验收坚持真 3D，H5 主界面的实现要重做。' },
    { level: 'mid', text: '书法字体完整版（6.5 MB 原体 / 6.26 MB 补字版）仍不进版本库，仓库只提交 1.20 MB 子集：子集覆盖 H5+Godot 当前全部会渲染的字，改文案后必须重跑 font:all，否则 font:audit 会红。交付包里带的是子集与字表清单。' },
    { level: 'mid', text: '旁白已退出界面、留作 P3 素材；旧稿仍受红线正则约束，但「是否剧透、史料口径是否稳妥」仍需人工复核。H5 尚未同步新版 P2 / P3。' },
    { level: 'mid', text: '两端物理落点差异还会体现在数值上：钢材加重前同一参考路径在 Windows 与 macOS 的第 5 封分别打出 2930 / 3020 分；加重并调脆木头、校徽减重后第 5 关改用 45°/0.9 一发路径，尚未在 macOS 复跑。可通关性回归不能只在一台机器上跑。' },
    { level: 'low', text: '校验工具链原先只在 macOS 上成立（GODOT_BIN 写死 .app 路径、BSD 的 stat -f、Godot --check-only 退出码假设、board-gen 里带空格路径的 shell 拼接）。2026-10-15 已修并在 Windows + Godot 4.7.2 上复跑全绿；另注意本机没装 Node，npm 脚本得借 Electron 内置 node 运行时才能跑。' },
    { level: 'low', text: '无 CI：改动登记校验与看板刷新依赖人工，时间一长容易与真实进度漂移。' },
  ],

  next: [
    { text: '改文案或补字后重跑 npm --prefix h5-demo run font:all，把两端 subset.ttf 同步为同一份并提交；font:audit 负责在缺字时变红', why: '子集已入库，但它是生成物；不重跑就会和文案脱节，缺字会静默回退楷体' },
    { text: '装好 Node（≥18）或统一约定校验用的 node 运行时，让 npm run track:check / godot:verify / h5 verify 在新机器上一条命令就能跑', why: '本机 npm 缺失，Node 侧校验只能靠借用运行时手工执行，等于把 AGENTS.md 的第 4 步变成隐性步骤' },
    { text: '真机手测 cipher-1958-demo 的触屏拖拽与帧率，并把 1~4 关难度调回有挑战（目前 5 关都能一发达成，第 5 关为 45°/0.9 一发）', why: '无渲染自检覆盖不到输入层与手感，而一发达成会让星级与后续关卡失去张力' },
    { text: '启动 Godot 主工程阶段一：真 3D 工作台 + 信封界面状态机', why: '交付目标在主工程，越早暴露引擎侧问题越好' },
    { text: '复核密信「历史背景」的史料口径', why: 'README §9 的待定项，涉及叙事红线' },
    { text: '把 changelog-check 与 h5 verify 接入提交前钩子或 CI', why: '让「每次功能改动都登记」真正不可绕过' },
  ],
};
