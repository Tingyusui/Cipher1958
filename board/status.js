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
    updatedAt: '2026-10-14',
    generatedNote: '本页数字分两类：① 人工自评（模块进度、契约状态、风险）来自本文件；② 事实类（git、台账、测试、关卡验证）由 node tools/board-gen.js 现场跑出来。',
  },

  headline: '玩法内核已经在 H5 端跑通且可自动验证；当前的卡点是把 UI / 叙事从 v0.1 的「关卡选择」迁到 v0.2 的「单一密信 + 旁白引入」，以及 Godot 主工程尚未开工。',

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
        '35 项单元测试通过：物理 / 关卡模拟 / 关卡数据 / 存档',
        '音画全部代码生成：仓库内无图片、无音频文件；BGM 为中科大校歌《永恒的东风》',
        'dist/ 可交付包 1.0.0 已构建（含字体子集与 SHA-256 清单）',
      ],
      evidence: ['npm test → 35 通过 / 0 失败', 'npm run check:levels → 5/5 可通关'],
      next: ['旁白引入接入后，回归一遍关卡全流程与结算'],
    },
    {
      id: 'h5-ui',
      name: 'H5 界面与叙事契约（v0.2）',
      weight: 20,
      progress: 25,
      status: '待返工',
      facts: [
        '已有场景：主界面 / 信件 / 档案 / 设置 / 关卡内 / 剧情浮层 / 结算浮层',
        '信件界面仍是「关卡选择器」：页码 1 / 5、上一关 / 下一关、未解锁锁定占位 —— README §0.3 要求清除',
        '缺少旁白引入（NARRATION）状态，也缺少密信三段式内容（历史背景 / 任务 / 策略提示）',
        '档案界面为未通关的关卡保留锁定占位，与 B-3 冲突',
        '主界面是平面 CSS 桌面，未体现 M-1 要求的空间纵深与桌沿切边',
      ],
      evidence: ['h5-demo/js/ui/app.js · EnvelopeScreen / ArchiveScreen 仍为选关结构'],
      next: [
        '删除关卡选择器：只展示队首密信（E-1 / E-2）',
        '新增旁白引入层与「拆封」流转（E-6 ~ E-10）',
        '密信内容重排为三段式并支持逐行显现（E-11 ~ E-14）',
        '档案去掉未通关锁定占位（B-3）',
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
      next: ['决定 3D 工作台的实现方式（真 3D / 伪 3D 透视）', '按 v0.2 搭主界面与信封界面状态机'],
    },
    {
      id: 'godot-demo',
      name: 'Godot 原型 cipher-1958-demo',
      weight: 10,
      progress: 50,
      status: '需返工',
      facts: [
        '7 个场景 + 7 个脚本：主菜单 / 关卡选择 / 剧情回顾 / 设置 / 关卡 / 玩家 / 障碍物',
        'GameManager autoload 负责场景切换、关卡数据与设置持久化',
        '关卡选择场景带页码与翻页箭头：与 E-1 / E-2 直接冲突；剧情回顾场景为未解锁关卡保留占位：与 B-3 冲突',
        'UI 使用系统字体，尚未接入郭沫若书法字体（G-4）',
        '缺陷：GameManager.SCENES["settings"] 指向 res://scenes/settings.tscn，实际文件是 settings_menu.tscn → 设置入口会加载失败',
      ],
      evidence: ['cipher-1958-demo/scripts/game_manager.gd:7'],
      next: ['修 SCENES 里的设置场景路径', '按 v0.2 改造：拆关卡选择、加旁白、密信三段式', '接入书法字体与统一 UI 主题'],
    },
    {
      id: 'art',
      name: '美术与素材',
      weight: 10,
      progress: 35,
      status: '进行中',
      facts: [
        '5 张概念设计图在 vibe_images/：主界面 / 信封 / 公文包 / 设置 / 关卡内',
        'H5 全部美术由代码绘制（渐变、纹理、破损裂纹），没有位图素材',
        '郭沫若书法字体已接入 H5，并抽出 931 KB 子集；字体缺 13 个 demo 用字，会回退系统楷体',
        'Godot 端尚未接入字体与材质规范',
      ],
      evidence: ['h5-demo/assets/font-charset.json 的 demoUsage.missing'],
      next: ['处理缺席汉字（换字或人工补字）', '确定关卡美术是否引入 AI 生成素材'],
    },
    {
      id: 'docs',
      name: '文档与执行标准',
      weight: 5,
      progress: 80,
      status: '进行中',
      facts: [
        'README.md 已升级为 UI 与叙事执行标准 v0.2：含规范性用语、验收清单、开发计划、偏离登记',
        'UI_DESIGN_BOARD.md 汇总五个场景的概念设计（其中「信封界面 = 关卡选择」已被 v0.2 废止，尚未标注）',
        'h5-demo 三份文档齐全：ARCHITECTURE / LEVEL_DESIGN / FONT',
        '待定：旁白文案终稿、史料口径复核、设置项清单、音效反馈',
      ],
      evidence: ['README 第 9 章「待定与偏离登记」共 6 项未决'],
      next: ['在 UI_DESIGN_BOARD.md 标注已废止章节，避免有人照着旧稿实现', '按 E-7 / E-8 撰写旁白引入文案终稿'],
    },
    {
      id: 'tracking',
      name: '工程与改动追踪',
      weight: 5,
      progress: 60,
      status: '进行中',
      facts: [
        '功能改动台账 CHANGELOG.md：已回填历史并覆盖到当前，未登记的功能类提交为 0',
        '校验脚本 tools/changelog-check.js：查未登记提交、pending 回填、sha 是否真实存在、条款号是否存在；发现未登记的功能改动会以退出码 1 失败（已用反面用例验证）',
        '本看板 board/ 与数据生成器 tools/board-gen.js：自检结果现场跑、不抄文档',
        '尚无 CI：校验依赖本地手动运行，容易漂移',
      ],
      evidence: ['node tools/changelog-check.js → 通过'],
      next: ['（可选）接入提交前钩子或 CI', '每次功能改动后重跑 node tools/board-gen.js 刷新本页'],
    },
  ],

  // ------------------------------------------------------------ v0.2 迁移清单（README §0.3）
  migration: {
    title: 'v0.2 迁移清单（README §0.3 要求清除的结构）',
    source: 'README.md §0.3 现状与差距对照表',
    items: [
      { action: '删除关卡索引 index 与上一封 / 下一封翻页，改为只取当前队首密信', clauses: 'E-1,E-2', status: 'todo', where: 'h5: app.js EnvelopeScreen；Godot 原型: level_select.gd' },
      { action: '删除页码指示（1 / 5）', clauses: 'E-1', status: 'todo', where: 'h5: index.html #page-indicator' },
      { action: '删除未解锁关卡的锁定占位记录', clauses: 'E-1,E-2', status: 'todo', where: 'h5: .level-record.locked；Godot 原型: story_archive.gd 未解锁占位' },
      { action: '通关星级 / 最佳分记录行移出信封界面，归入公文包档案', clauses: 'B-4', status: 'todo', where: 'h5: EnvelopeScreen 仍渲染星星与最佳分' },
      { action: '标题 / 背景故事 / 核心机制 / 「开始阅读」保留，但重排为「旁白 → 密信」两段式', clauses: 'E-6,E-11', status: 'todo', where: 'h5: scene-envelope' },
      { action: '新增旁白引入层（不含密信内容、任务与玩法提示）', clauses: 'E-6~E-10', status: 'todo', where: '两个工程均无' },
      { action: '密信内容补齐三块：历史背景 / 实体任务 / 可执行策略提示', clauses: 'E-11,E-12', status: 'todo', where: 'h5: 关卡 intro 文本需重写' },
    ],
  },

  // ------------------------------------------------------------ 契约达标矩阵
  contract: {
    note: '逐条对照 README 的硬性条款。状态为人工判断；标「待核查」的是还没人逐条核对过的条目，不等于合规。',
    groups: [
      {
        id: 'M',
        title: '第 2 章 · 主界面',
        clauses: [
          { id: 'M-1', status: 'todo', note: '要求 3D 工作台局部特写（透视、落地投影、桌沿被画框切断）。H5 为平面 CSS 桌面；实现方式（真 3D / 伪 3D）仍列在 README §9 待定项' },
          { id: 'M-2', status: 'done', note: '左信封、右公文包，构图平衡：H5 与 Godot 原型均有' },
          { id: 'M-3', status: 'done', note: '主界面无关卡列表 / 章节网格' },
          { id: 'M-4', status: 'partial', note: '常驻控件基本精简；H5 额外常驻一行操作提示文案，是否算「多余常驻控件」待定' },
          { id: 'M-5', status: 'todo', note: '全通关后的空信封态（封口敞开、无印章、给出「密信已全部送达」提示）未实现' },
          { id: 'M-6', status: 'partial', note: '无记录时公文包可打开；但内页是 5 个锁定占位文件夹，不是「一张空白档案页 + 档案尚未归档」提示' },
          { id: 'M-7', status: 'partial', note: 'H5 标题已用郭沫若书法体；Godot 原型仍为系统字体' },
          { id: 'M-8', status: 'done', note: '右下角设置 / 退出，上下排列，纸条样式' },
          { id: 'M-9', status: 'partial', note: '有悬停与点击反馈；未见「毛笔下划线 / 一笔黑线加圈」与点击后左右多次画线效果' },
        ],
      },
      {
        id: 'E',
        title: '第 3 章 · 信封界面',
        clauses: [
          { id: 'E-1', status: 'todo', note: '信封界面仍出现翻页箭头、页码与锁定占位 —— 与条款直接冲突（两个工程都是）' },
          { id: 'E-2', status: 'todo', note: '未实现「只展示队首那一封」；H5 用 index 在 5 封之间翻页' },
          { id: 'E-3', status: 'todo', note: '无独立的「拾起」状态与侧光特写' },
          { id: 'E-6', status: 'todo', note: '拿起信封后触发旁白引入：完全未实现' },
          { id: 'E-7', status: 'todo', note: '旁白三项功能（背景 / 张力 / 牵引）无载体，文案也未撰写' },
          { id: 'E-8', status: 'todo', note: '旁白「不剧透、不给目标、不给提示、不出现具体数值与真实人名」的红线尚无文本可验' },
          { id: 'E-9', status: 'todo', note: '全屏旁白层 + 逐行显现 + 弦乐与纸张摩擦音效未实现' },
          { id: 'E-10', status: 'todo', note: '旁白点击跳过、结束后出现「拆封」入口未实现' },
          { id: 'E-11', status: 'todo', note: '密信三块内容（历史背景 / 实体任务 / 策略提示）当前是「背景故事 + 核心机制」两段，缺可执行策略提示' },
          { id: 'E-12', status: 'partial', note: '关卡文案已按 5.2 做过包装，但三段式结构补齐后需重新过一遍用词' },
          { id: 'E-13', status: 'partial', note: '信纸样式接近概念图；撕裂 / 卷曲边缘与正文滚动尚未做全' },
          { id: 'E-14', status: 'partial', note: '有逐行显现与页尾按钮；缺少「点击暂停或立即显示全文」' },
          { id: 'E-15', status: 'done', note: '密信页只回退到主界面，不回退到关卡选择' },
          { id: 'E-16', status: 'todo', note: '通关后回到主界面自动换成下一封：H5 有解锁与推进逻辑，但未实现「信封信纸自动换封」' },
          { id: 'E-17', status: 'done', note: '进度落在 localStorage 存档（版本化、损坏回退），并有单元测试覆盖' },
        ],
      },
      {
        id: 'B',
        title: '第 4 章 · 公文包与其余界面',
        clauses: [
          { id: 'B-1', status: 'partial', note: 'H5 档案界面为多文件形式、每关一份；但内含未通关占位，且未按 v0.2 重排' },
          { id: 'B-2', status: 'done', note: '点击已通关档案可回看该关剧情' },
          { id: 'B-3', status: 'todo', note: '未通关的密信仍以锁定档案占位（H5 与 Godot 原型均是）—— 与条款冲突' },
          { id: 'B-4', status: 'partial', note: '档案已含星级与最佳成绩；但信封界面同时也显示，需按 §0.3 从信封移除' },
          { id: 'B-5', status: 'partial', note: '有展开交互；文件夹「抽出 / 推入」动效未见' },
        ],
      },
      {
        id: 'G',
        title: '第 1 章 · 全局约束',
        clauses: [
          { id: 'G-1', status: 'done', note: '1958 年与两弹一星贯穿文案；BGM 用中科大校歌《永恒的东风》' },
          { id: 'G-3', status: 'done', note: '米黄 / 棕 / 墨色暖色系，与 UI_DESIGN_BOARD.md 色彩规范一致' },
          { id: 'G-4', status: 'partial', note: 'H5 已接书法体（标题 / 按钮 / 强调），正文仿宋；Godot 端未接' },
          { id: 'G-5', status: 'partial', note: '整体为纸质质感；个别控件（如部分按钮hover态）需逐屏复核是否有现代扁平味' },
          { id: 'G-6', status: 'partial', note: '信封 = 开始游戏唯一入口、公文包 = 已通关叙事唯一回顾入口；方向正确，但信封内仍在选关、档案内仍有占位' },
          { id: 'G-7', status: 'unchecked', note: '「禁止出现」清单尚未对全部玩家可见文本逐条核对' },
        ],
      },
      {
        id: 'T',
        title: '第 5 章 · 文案与叙事规范',
        clauses: [
          { id: 'T-1', status: 'partial', note: '已扫描 i18n 与页面文本，未见「系统 / 进度条 / 加载中」等现代词汇；全量文本仍需人过一遍' },
          { id: 'T-2', status: 'todo', note: '策略提示必须可执行；当前关卡文案只有「核心机制」概述，无角度 / 力度 / 瞄准点级别建议' },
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
        { name: '主页面：3D 工作台与道具布局（M-1 ~ M-4）', status: 'doing', note: 'H5 有平面版；Godot 主工程未开工' },
        { name: '进入游戏 / 设置 / 退出 UI（M-7 ~ M-9）', status: 'done', note: 'H5 已可用' },
        { name: '信封界面：队首密信读取与存档队首计算（E-2 / E-17）', status: 'doing', note: '存档与解锁已就绪；队首语义与界面未改' },
        { name: '旁白引入层（E-6 ~ E-10）', status: 'todo', note: '两个工程均无' },
        { name: '密信三段式布局（E-11 ~ E-15）', status: 'todo', note: '缺实体任务与可执行策略提示' },
        { name: '关卡内基础 UI 与第一个 Demo 关卡', status: 'done', note: 'H5 已有 HUD、暂停菜单与 5 个关卡' },
      ],
    },
    {
      id: 'p2',
      title: '阶段二 · 核心玩法',
      items: [
        { name: '可拉动的弹弓、可抛出的校徽、可摧毁的障碍、可命中并反馈的目标', status: 'done', note: 'H5 已实现，且关卡可通关性可自动验证' },
        { name: '物理碰撞、积分系统、获胜结算（按 5.2 包装显示）', status: 'done', note: '结算用「战果 / 任务达成」措辞，未出现工程词汇' },
        { name: 'Godot 端玩法内核实现', status: 'todo', note: '主工程未开工，原型只有玩家移动与跳跃脚手架' },
      ],
    },
    {
      id: 'p3',
      title: '阶段三 · 叙事系统',
      items: [
        { name: '进入关卡与关卡结束的读信界面（支持跳过）', status: 'done', note: 'H5 剧情浮层 + 跳过按钮' },
        { name: '文案撰写（旁白 / 密信三段式 / 结语）', status: 'doing', note: '关卡剧情与结语已有中英双语；旁白未写' },
        { name: '公文包档案归档（B-1 ~ B-5）', status: 'doing', note: '有档案界面与回看；需去占位、加抽出动效' },
      ],
    },
  ],

  // ------------------------------------------------------------ 风险与偏离
  risks: [
    { level: 'high', text: '契约迁移成本集中在两处分头返工（H5 与 Godot 原型都按 v0.1 的关卡选择建成），容易只改一端，导致验收项「两工程行为一致」失守。' },
    { level: 'high', text: 'Godot 主工程零代码，阶段一的 3D 工作台是整个项目工期与风险的最大不确定项。' },
    { level: 'high', text: 'Godot 原型存在运行期缺陷：设置场景路径指向不存在的 settings.tscn，点击设置会加载失败（尚未修复）。' },
    { level: 'mid', text: 'M-1 的实现方式未定（H5 端真 3D 还是伪 3D 透视），直接影响主界面验收与工作量估算。' },
    { level: 'mid', text: '字体缺 13 个 demo 用字（含标题用字「鸟」「难」等），标题会回退系统楷体，影响 G-4 观感。' },
    { level: 'mid', text: '旁白与史料口径尚未复核：E-8 要求不落地具体日期、地名与真实姓名，文案阶段容易越线。' },
    { level: 'low', text: '无 CI：改动登记校验与看板刷新依赖人工，时间一长容易与真实进度漂移。' },
  ],

  next: [
    { text: '按 v0.2 改造 h5-demo 信件界面：拆关卡选择 → 加旁白引入 → 密信三段式', why: '同时解掉 E-1 / E-2 / E-6 / E-11 四组冲突，且 H5 可立即自检与回归' },
    { text: '修 cipher-1958-demo 的 GameManager.SCENES["settings"] 路径缺陷', why: '一行改动，消除设置入口加载失败' },
    { text: '拍定 3D 工作台在 H5 的实现方式并登记到 README §9', why: 'M-1 的前置决策，卡住主界面验收' },
    { text: '启动 Godot 主工程阶段一：主界面 + 信封界面状态机', why: '交付目标在主工程，越早暴露引擎侧问题越好' },
    { text: '把 changelog-check 接入提交前钩子或 CI', why: '让「每次功能改动都登记」真正不可绕过' },
  ],
};
