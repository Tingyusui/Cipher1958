// 本文件由 tools/board-gen.js 自动生成，请勿手改。
// 人工维护的进度 / 契约状态写在 board/status.js；重新生成：node tools/board-gen.js
window.BOARD_GENERATED = {
  "generatedAt": "2026-12-14T23:38:11.198Z",
  "generatedAtLocal": "2026/12/15 07:38:11",
  "generator": "tools/board-gen.js",
  "git": {
    "totalCommits": 158,
    "firstCommitDate": "2026-10-09",
    "head": {
      "sha": "839b88e",
      "date": "2026-12-15",
      "subject": "chore(release): 将桌面正式版版本号更新至 1.0.0"
    },
    "branch": "main",
    "dirty": 5,
    "commitsLast7Days": 10,
    "byType": {
      "chore": 40,
      "fix": 25,
      "docs": 15,
      "feat": 52,
      "other": 7,
      "ui": 12,
      "refactor": 4,
      "merge": 1,
      "docx": 1,
      "delete": 1
    },
    "recent": [
      {
        "sha": "839b88e",
        "date": "2026-12-15",
        "subject": "chore(release): 将桌面正式版版本号更新至 1.0.0"
      },
      {
        "sha": "856e8c0",
        "date": "2026-12-15",
        "subject": "fix(tooling): 补齐书法字体署名并校正桌面发行包启动说明"
      },
      {
        "sha": "7175d5a",
        "date": "2026-12-14",
        "subject": "docs: 回填 CHG-0142 并刷新桌面发行验收看板"
      },
      {
        "sha": "f6bf814",
        "date": "2026-12-14",
        "subject": "feat(tooling): 打包 macOS、Windows 和 Linux 发行候选并回测包内关卡"
      },
      {
        "sha": "f61a24a",
        "date": "2026-12-14",
        "subject": "fix(cipher-1958): 避免转场小信封拦截快速返回后的点击"
      },
      {
        "sha": "53be529",
        "date": "2026-12-14",
        "subject": "fix(cipher-1958): 为缺少中文字体的桌面系统补齐书法标题与正文缺字"
      },
      {
        "sha": "9978ec6",
        "date": "2026-12-14",
        "subject": "docs: 回填 CHG-0139 并刷新分线投递验收看板"
      },
      {
        "sha": "259e087",
        "date": "2026-12-14",
        "subject": "feat(cipher-1958): 分线投递校史与支线密信并按卷归档、悬挂勋章"
      },
      {
        "sha": "356c5e7",
        "date": "2026-12-14",
        "subject": "docs: 回填 CHG-0134 并刷新看板"
      },
      {
        "sha": "393e205",
        "date": "2026-12-14",
        "subject": "feat(cipher-1958): 接入三组正式任务与十九封密信"
      },
      {
        "sha": "f9cb509",
        "date": "2026-11-24",
        "subject": "fix :修复部分内容，仍有残留bug"
      },
      {
        "sha": "8ae768c",
        "date": "2026-11-11",
        "subject": "Merge branch 'main' of https://git.intl.llco.xyz/QFR-Studio/Cipher1958"
      }
    ]
  },
  "changelog": {
    "available": true,
    "ok": true,
    "counts": {
      "entries": 138,
      "exempt": 12,
      "featureCommits": 81,
      "registered": 81,
      "unregistered": 0,
      "pending": 0,
      "errors": 0,
      "warnings": 0
    },
    "entries": [
      {
        "id": "CHG-0143",
        "date": "2026-12-15",
        "type": "fix",
        "area": "tooling",
        "summary": "桌面包随附书法字体子集的来源及版权信息，启动说明保留签名提示并移除测试包字样",
        "clauses": [
          "G-4",
          "P-2",
          "P-3",
          "P-4"
        ],
        "commits": [
          "856e8c0"
        ],
        "evidence": "npm run godot:release、检查四个归档的 README.txt 和 Notices 文件",
        "pending": false
      },
      {
        "id": "CHG-0142",
        "date": "2026-12-14",
        "type": "feat",
        "area": "tooling",
        "summary": "新增 macOS 通用包、Windows x86_64 和 Linux 双架构打包，保留同窗来信共享依赖，解压校验架构、macOS 签名和逐关首帧并生成 SHA-256",
        "clauses": [
          "E-16",
          "E-17",
          "G-4",
          "P-2",
          "P-3",
          "P-4"
        ],
        "commits": [
          "f6bf814"
        ],
        "evidence": "npm run godot:release、npm run verify、在 Apple Silicon 实机打开解压后的应用并退出",
        "pending": false
      },
      {
        "id": "CHG-0141",
        "date": "2026-12-14",
        "type": "fix",
        "area": "cipher-1958",
        "summary": "小信封抬起后停止接收鼠标事件，快速返回书桌时淡出的图层不再挡住主线信封",
        "clauses": [
          "M-5",
          "M-10",
          "E-16"
        ],
        "commits": [
          "f61a24a"
        ],
        "evidence": "npm run godot:verify、连续运行 nav_probe.tscn",
        "pending": false
      },
      {
        "id": "CHG-0140",
        "date": "2026-12-14",
        "type": "fix",
        "area": "cipher-1958",
        "summary": "书法标题和系统正文字体缺字时使用随包楷体，补全无中文字体环境中的来信、旁白和勋章文字",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "53be529"
        ],
        "evidence": "python3 cipher-1958/assets/fonts/desk_kai.py、npm run godot:verify",
        "pending": false
      },
      {
        "id": "CHG-0139",
        "date": "2026-12-14",
        "type": "feat",
        "area": "cipher-1958",
        "summary": "校史主线完成三封、六封后分别寄来戈壁和同窗邀请信，三线独立投递，主线档案分卷收纳，七枚支线勋章沿公文包后盖透视悬挂并可取下读旁白、放回或重玩",
        "clauses": [
          "G-6",
          "M-2",
          "M-4",
          "M-5",
          "M-10",
          "E-2",
          "E-16",
          "E-17",
          "B-1",
          "B-4",
          "B-6",
          "B-9",
          "B-10",
          "L-3",
          "T-1"
        ],
        "commits": [
          "259e087"
        ],
        "evidence": "npm run godot:verify、Godot screen_shot.tscn -- --routes",
        "pending": false
      },
      {
        "id": "CHG-0134",
        "date": "2026-12-14",
        "type": "feat",
        "area": "cipher-1958",
        "summary": "将三人合并版接入正式工程入口，按 Rongjin 主线、QP0901、Flyto 顺序投递十九封密信，沿用合并版存档",
        "clauses": [
          "G-8",
          "E-16",
          "E-17",
          "B-6",
          "L-1",
          "L-2",
          "L-3",
          "S-1"
        ],
        "commits": [
          "393e205"
        ],
        "evidence": "npm run catalog:check、Godot 正式入口、逐关加载与投递队首验证",
        "pending": false
      },
      {
        "id": "CHG-0128",
        "date": "2026-12-13",
        "type": "fix",
        "area": "cipher-1958",
        "summary": "抢图纸和口粮的弹丸碰到构件或地面后减速反弹，瞄准轨迹和实际弹道统一首个碰撞位置，弹丸停下后再处理回位和弹药用尽",
        "clauses": [
          "L-1",
          "L-2"
        ],
        "commits": [
          "2163995"
        ],
        "evidence": "Godot 4.7.2 验证构件反弹、地面弹跳、反弹后二次命中及原通关和粮袋落地路径",
        "pending": false
      },
      {
        "id": "CHG-0127",
        "date": "2026-12-07",
        "type": "feat",
        "area": "cipher-1958",
        "summary": "加深木板纹理与边缘，抢图纸采用木质火源并移除纸包标字，口粮可击断支架使木箱坠碎，保留三块台体并在粮袋落地时判负",
        "clauses": [
          "G-3",
          "G-5",
          "L-1",
          "L-2"
        ],
        "commits": [
          "2163995"
        ],
        "evidence": "Godot 投掷回归覆盖直接清箱、打支架落箱、台体耐撞、粮袋落地和最后一发结算",
        "pending": false
      },
      {
        "id": "CHG-0126",
        "date": "2026-12-07",
        "type": "ui",
        "area": "cipher-1958",
        "summary": "QP0901 四关对齐 Rongjin 分支 c842b34 的档案纸质水粉风格，复用砖院、地面、木架、木板、木箱和石块，接入新绘戈壁、仓房和道具贴图",
        "clauses": [
          "G-2",
          "G-3",
          "G-5",
          "L-2"
        ],
        "commits": [
          "2163995"
        ],
        "evidence": "Godot 4.7.2 四关渲染对照、三关原有投掷路线与点火连锁演出回归",
        "pending": false
      },
      {
        "id": "CHG-0125",
        "date": "2026-12-07",
        "type": "feat",
        "area": "cipher-1958",
        "summary": "点火改为单次中子注入的连锁演出，移动原子核经碰撞裂变并继续发射中子，第 16 次裂变触发白闪与蘑菇云",
        "clauses": [
          "E-12",
          "G-3",
          "G-4",
          "L-1",
          "L-2",
          "L-3"
        ],
        "commits": [
          "2163995"
        ],
        "evidence": "Godot 4.7.2 实机验证中子源与按钮注入、连锁分裂、暂停继续、白闪过场、重开结算与回书桌",
        "pending": false
      },
      {
        "id": "CHG-0124",
        "date": "2026-12-07",
        "type": "feat",
        "area": "cipher-1958",
        "summary": "抢图纸、口粮和点火改用远景观察与跟弹镜头，仓房开场燃烧暂缓蔓延，口粮一发起手分两处取粮，点火改为微观悬浮靶与白闪后的蘑菇云插图",
        "clauses": [
          "E-12",
          "G-3",
          "G-4",
          "L-1",
          "L-2",
          "L-3"
        ],
        "commits": [
          "2163995"
        ],
        "evidence": "Godot 4.7.2 三关参考路径、开场与暂停、图纸超时、口粮失败重开、点火过场渲染及五个任务包首帧",
        "pending": false
      },
      {
        "id": "CHG-0123",
        "date": "2026-12-07",
        "type": "ui",
        "area": "cipher-1958",
        "summary": "抢图纸、口粮和点火沿用黑风口的戈壁底色、构件纹理、弹弓和纸质界面，并细化图纸、粮袋与触发装置",
        "clauses": [
          "G-2",
          "G-3",
          "G-4",
          "G-5",
          "L-2"
        ],
        "commits": [
          "2163995"
        ],
        "evidence": "Godot 渲染画面对照、任务包校验、黑风口与三关玩法回归",
        "pending": false
      },
      {
        "id": "CHG-0122",
        "date": "2026-12-02",
        "type": "feat",
        "area": "cipher-1958",
        "summary": "增加抢图纸、口粮和点火任务包，涵盖断木隔火、节省口粮与高架补给、限时连锁和白屏结算，终章归档展示单句回函",
        "clauses": [
          "E-11",
          "E-12",
          "B-2",
          "B-6",
          "L-1",
          "L-2",
          "T-2"
        ],
        "commits": [
          "2163995"
        ],
        "evidence": "npm run catalog:check、Godot 无渲染验证三关通关和失败、补给、超时、重开及单句回函",
        "pending": false
      },
      {
        "id": "CHG-0138",
        "date": "2026-12-01",
        "type": "ui",
        "area": "cipher-1958",
        "summary": "黑风口密信省略行动建议，风况由风向旗呈现，最后一发居中闪现可点击收起的沙尘提醒",
        "clauses": [
          "E-11",
          "E-12",
          "G-4",
          "L-2",
          "T-2"
        ],
        "commits": [
          "2163995"
        ],
        "evidence": "任务包校验、信纸和末发提醒的 Godot 无渲染交互回归",
        "pending": false
      },
      {
        "id": "CHG-0137",
        "date": "2026-12-01",
        "type": "ui",
        "area": "cipher-1958",
        "summary": "黑风口风线按当前风速持续在背景中移动，镜头扫入的风线延续原有轨迹，换风时保留累计位移",
        "clauses": [
          "L-2"
        ],
        "commits": [
          "2163995"
        ],
        "evidence": "Godot 无渲染风线位移、镜头相对速度、第三发通关与重开验证",
        "pending": false
      },
      {
        "id": "CHG-0136",
        "date": "2026-12-01",
        "type": "ui",
        "area": "cipher-1958",
        "summary": "黑风口沙线、沙幕和弹弓周围清晰区随关卡背景移动，风向预告留在界面",
        "clauses": [
          "L-2"
        ],
        "commits": [
          "2163995"
        ],
        "evidence": "Godot 无渲染镜头坐标、第三发沙尘与三发通关重开验证",
        "pending": false
      },
      {
        "id": "CHG-0135",
        "date": "2026-12-01",
        "type": "perf",
        "area": "cipher-1958",
        "summary": "黑风口用着色器绘制沙幕，镜头运动时仅更新清晰区位置；减少风向预告和瞄准层的重复绘制，结算后停用风沙层",
        "clauses": [
          "L-1",
          "L-2"
        ],
        "commits": [
          "2163995"
        ],
        "evidence": "Godot 4.7.2 无渲染三发通关与风沙、暂停、重开、退出验证，正式版自检 100/100，Demo 参考路径 5/5",
        "pending": false
      },
      {
        "id": "CHG-0121",
        "date": "2026-11-12",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "黑风口改为逐发二维风：弱逆风上升、一级逆风上升与六级顺风下沉，物理和预测同步计入 ay；所有非零风都有随强度增密的沙粒，沙尘发隐藏全部瞄准辅助，黄沙蒙版从边缘向弹弓渐浅并保持弹弓周围清晰；参考路径调整为 55°/100%→58°/100%",
        "clauses": [
          "W-1",
          "W-2",
          "W-3",
          "T-2"
        ],
        "commits": [
          "f9cb509"
        ],
        "evidence": "两次常速 2370 分/2 发/3 星；55°→62°→55° 三发沙尘修正通关；实渲染弱风与沙尘截图，STORM_AIDS visible=false、points=0；godot-check 46 脚本、SELFCHECK 104、SMOKE 119 通过",
        "pending": false
      },
      {
        "id": "CHG-0120",
        "date": "2026-11-11",
        "type": "fix",
        "area": "tooling",
        "summary": "changelog-check 的 README 条款识别补充 W 风力关卡前缀，避免 W-1~W-3 被误报为不存在；同时回填 85cf35e 对应的 CHG-0110~0112",
        "clauses": [
          "W-1",
          "W-2",
          "W-3"
        ],
        "commits": [
          "739b13f"
        ],
        "evidence": "node tools/changelog-check.js 全量校验",
        "pending": false
      },
      {
        "id": "CHG-0119",
        "date": "2026-11-11",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "新增第六封密信「黑风口」独立关卡：高钢架与远石梁四靶、两级/一级逆风后接六级顺风沙尘，逐发风向袋预告、风力同步预测与沙尘 8 点截短预览；补齐叙事/回函/策略及独立回放调试台，不改原五关与 H5",
        "clauses": [
          "W-1",
          "W-2",
          "W-3",
          "T-2"
        ],
        "commits": [
          "739b13f"
        ],
        "evidence": "参考路径 55°/100%→60°/100% 两次常速均为 2370 分/2 发/3 星；实渲染首发与沙尘发截图检查通过；godot-check 43 脚本、catalog 6 项通过",
        "pending": false
      },
      {
        "id": "CHG-0118",
        "date": "2026-11-11",
        "type": "docs",
        "area": "docs",
        "summary": "新增黑风口风力关卡契约 W-1~W-3：独立场景与确定风序列、同步长风力弹道预测、当前/下一发预告及沙尘暴截短预览",
        "clauses": [
          "W-1",
          "W-2",
          "W-3"
        ],
        "commits": [
          "739b13f"
        ],
        "evidence": "README 4.4 与验收清单；godot-check 43 脚本通过",
        "pending": false
      },
      {
        "id": "CHG-0117",
        "date": "2026-11-10",
        "type": "fix",
        "area": "cipher-1958",
        "summary": "正式工程落在 cipher-1958/，Godot 运行直达书桌与签收样板；cipher-1958-demo/ 独立启动原五关，协作和导出入口指向正式目录",
        "clauses": [
          "M-5",
          "E-14",
          "E-16",
          "B-2",
          "L-3"
        ],
        "commits": [
          "0053572"
        ],
        "evidence": "npm run godot:verify + 两工程默认启动 + npm run godot:pack",
        "pending": false
      },
      {
        "id": "CHG-0116",
        "date": "2026-11-10",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "正式版与 Demo 恢复共用完整信纸设置，画质即时应用、清档保留偏好并给出反馈",
        "clauses": [
          "S-1",
          "B-9"
        ],
        "commits": [
          "230ebb6"
        ],
        "evidence": "npm run godot:verify",
        "pending": false
      },
      {
        "id": "CHG-0115",
        "date": "2026-11-10",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "正式版默认投递最简签收样板，复用 Demo 美术、拆封、纸质结算和回函，保留原五关可玩 Demo",
        "clauses": [
          "E-14",
          "E-16",
          "E-18",
          "B-2",
          "B-6",
          "L-1",
          "L-3"
        ],
        "commits": [
          "230ebb6"
        ],
        "evidence": "npm run godot:verify + npm run godot:pack",
        "pending": false
      },
      {
        "id": "CHG-0114",
        "date": "2026-11-10",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "正式存档校验字段并原子替换，读取备份及原型旧档；设置收敛为生效的音效与清档",
        "clauses": [
          "E-17",
          "S-1"
        ],
        "commits": [
          "07530da"
        ],
        "evidence": "npm run godot:verify",
        "pending": false
      },
      {
        "id": "CHG-0113",
        "date": "2026-11-10",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "启动正式 Godot 版，支持三人独立任务包、按发行顺序投递、开发预览、任务结算与重开；旧样例与正式运行隔离",
        "clauses": [
          "E-16",
          "E-17",
          "E-18",
          "B-1",
          "B-4",
          "B-6",
          "L-1",
          "L-2"
        ],
        "commits": [
          "07530da"
        ],
        "evidence": "npm run verify + npm run godot:pack",
        "pending": false
      },
      {
        "id": "CHG-0112",
        "date": "2026-11-03",
        "type": "fix",
        "area": "tooling",
        "summary": "godot-arena.sh 从任务目录提取关卡列表时剥掉 Windows Python 输出的 \\r：此前 LEVELS 元素带 \\r 尾（bash -x 实测 $'1\\r'），shots_for_level 查 arena.json 全部落空，第 1~4 关误报「没有参考路径」",
        "clauses": [],
        "commits": [
          "85cf35e"
        ],
        "evidence": "修复后 godot-arena 全绿 exit=0，5/5 关按参考路径一发达成",
        "pending": false
      },
      {
        "id": "CHG-0111",
        "date": "2026-11-03",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "两处界面小修：档案夹悬停删除抬起/缩放/z 序抬升（_lift/_drop 移除），只保留轮廓呼吸暖光与标题成绩浮签，点击仍由 play_pull 抽出并展开回函，冒烟补「悬停保持原位」断言；关卡结算「再来一次」文字改黑色并覆盖 normal/hover/pressed/focus 四态（修 grab_focus 后回退默认主题浅色字）",
        "clauses": [
          "B-5"
        ],
        "commits": [
          "85cf35e"
        ],
        "evidence": "godot-check 40 脚本全过；godot-arena 静态 90/90、冒烟 117/117（含新断言）、导航 33/33、5/5 关可通关，exit=0",
        "pending": false
      },
      {
        "id": "CHG-0110",
        "date": "2026-11-03",
        "type": "docs",
        "area": "docs",
        "summary": "B-5 契约修订：档案夹悬停仅沿轮廓亮起呼吸暖光、保持原位（废止悬停抽出/抬起），点击后才抽出展开回函，合上推回归位；验收清单同步",
        "clauses": [
          "B-5"
        ],
        "commits": [
          "85cf35e"
        ],
        "evidence": "按用户复审要求对照 README 4.1 与验收清单",
        "pending": false
      },
      {
        "id": "CHG-0109",
        "date": "2026-10-29",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "合上档案后等待夹页实际归位动画完成再恢复操作，替代同长度计时器，修复偶发页面已恢复但夹页仍禁用的一帧竞态",
        "clauses": [
          "B-5",
          "B-8"
        ],
        "commits": [
          "8442fa6"
        ],
        "evidence": "真实输入导航回归 + npm run verify",
        "pending": false
      },
      {
        "id": "CHG-0108",
        "date": "2026-10-29",
        "type": "refactor",
        "area": "cipher-1958-demo",
        "summary": "增加有序任务目录，以稳定 ID 关联存档与档案；每项独立指定玩法场景、回函、评分和回忆开关，支持增减/重排与无分数任务，纸叠间距按数量计算并移除五封完成提示",
        "clauses": [
          "E-2",
          "E-16",
          "E-17",
          "B-1",
          "B-4",
          "B-6"
        ],
        "commits": [
          "e8fb8b5"
        ],
        "evidence": "npm run catalog:check + npm run test:tools + npm run godot:verify",
        "pending": false
      },
      {
        "id": "CHG-0107",
        "date": "2026-10-29",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "档案改为牛皮档案夹内页上的单页完成回函，与密信三段结构对应；删除旧剧情/结语拼接、下一页与页码，不再复用撕裂信纸；五份演示回复以已办妥口吻回信，长文内页滚动",
        "clauses": [
          "B-2",
          "B-5",
          "B-6",
          "B-8"
        ],
        "commits": [
          "e8fb8b5",
          "0d3ebb6"
        ],
        "evidence": "review/2026-10-29-archive-reply/REVIEW.md + npm run godot:verify",
        "pending": false
      },
      {
        "id": "CHG-0106",
        "date": "2026-10-29",
        "type": "docs",
        "area": "docs",
        "summary": "用户决定只维护 Godot：冻结 H5，移除默认 H5/parity 校验与 CI 依赖，看板只采集 Godot；同步仓库协作规则与正式任务制作路线",
        "clauses": [
          "G-6"
        ],
        "commits": [
          "8a02a6e"
        ],
        "evidence": "npm run test:tools + npm run catalog:check + npm run board",
        "pending": false
      },
      {
        "id": "CHG-0105",
        "date": "2026-10-29",
        "type": "fix",
        "area": "h5-demo",
        "summary": "同步 Esc 分层返回：档案重读先合上再回书桌，信封与设置可退出，长按及转场期间不重复导航；新增三个键盘事件行为回归",
        "clauses": [
          "B-9",
          "E-15"
        ],
        "commits": [
          "ec30663"
        ],
        "evidence": "node --test h5-demo/tests/navigation.test.js + npm --prefix h5-demo run verify",
        "pending": false
      },
      {
        "id": "CHG-0104",
        "date": "2026-10-29",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "自检存档改为内存模式：静态、冒烟、导航、截图与自动打靶入口均禁用落盘，避免测试成绩覆盖玩家进度；复跑截图及完整验证前后正式存档 SHA-256 一致",
        "clauses": [
          "E-17"
        ],
        "commits": [
          "32f238f"
        ],
        "evidence": "review/2026-10-29-framework/REVIEW.md + npm run godot:verify",
        "pending": false
      },
      {
        "id": "CHG-0103",
        "date": "2026-10-29",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "框架交互复核：档案返回按钮移到包口前景之上，抽信改为单张信纸连续移动并取消打开及合上闪白；补档案/信封/设置分层 Esc 返回、滚动正文点击显现、存档队首读取、齿轮防重复切场与结算防暂停遮蔽；先修订 B-8 并新增 B-9，增加真实鼠标/键盘导航与按钮像素验证",
        "clauses": [
          "B-2",
          "B-5",
          "B-8",
          "B-9",
          "E-2",
          "E-14",
          "E-15",
          "E-18",
          "M-8"
        ],
        "commits": [
          "8442fa6"
        ],
        "evidence": "review/2026-10-29-framework/REVIEW.md + npm run godot:verify",
        "pending": false
      },
      {
        "id": "CHG-0102",
        "date": "2026-10-27",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "修正档案包口真实内沿与右前角标定，补右侧壁遮挡并同步内底转角；新增前沿/右角三倍截图及有纸与无纸包壁像素对照，命中与显示共用轮廓",
        "clauses": [
          "B-5",
          "B-7",
          "G-5"
        ],
        "commits": [
          "a56167c"
        ],
        "evidence": "review/2026-10-27-archive-rim/REVIEW.md + npm run godot:verify + npm run track:check",
        "pending": false
      },
      {
        "id": "CHG-0101",
        "date": "2026-10-27",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "公文包放大 17% 并左移成为视觉中心；建立包底与纸叠的三维坐标投影模型，纸面/文字/命中共用单应映射，毛边阴影落在相邻支撑层，新增包底网格校准截图；先同步 README B-7 新构图",
        "clauses": [
          "B-4",
          "B-5",
          "B-7",
          "B-8",
          "G-5"
        ],
        "commits": [
          "7d438a6"
        ],
        "evidence": "review/2026-10-27-archive-model/REVIEW.md + npm run godot:verify + npm run track:check",
        "pending": false
      },
      {
        "id": "CHG-0100",
        "date": "2026-10-27",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "重构档案美术合成：重绘无孔牛皮纸夹，纸面文字辉光同透视；包口改用同底图多边形遮挡并统一暗角，透明边与被包口遮住区域不响应点击；补全空态及 1/3/5 份档案截图，悬停显示完整标题与成绩",
        "clauses": [
          "G-2",
          "G-3",
          "G-5",
          "B-4",
          "B-5",
          "B-7",
          "B-8"
        ],
        "commits": [
          "7d438a6"
        ],
        "evidence": "review/2026-10-27-archive/REVIEW.md + npm run godot:verify + npm run track:check",
        "pending": false
      },
      {
        "id": "CHG-0099",
        "date": "2026-10-27",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "美术复核修整：设置页统一皮革底与素旧信纸，移除压字花边及铜钱玉石滑块，统一墨迹把手与纸色下拉菜单；档案重读改为页首左对齐，火漆硬色环改为连续蜡面明暗；H5 同步设置色板、墨迹控件与重读排版",
        "clauses": [
          "G-2",
          "G-3",
          "G-4",
          "G-5",
          "B-2"
        ],
        "commits": [
          "49ffa91"
        ],
        "evidence": "review/2026-10-27-ui/REVIEW.md（实机截图；H5 65 通过 / 2 TODO + 5/5；Godot 断言通过但既有 macOS 引擎错误使总命令失败）",
        "pending": false
      },
      {
        "id": "CHG-0098",
        "date": "2026-10-27",
        "type": "docs",
        "area": "docs",
        "summary": "收敛 Godot 交付路线，明确两端验收范围与分阶段完成证据，修正过期工程说明和信封返回态",
        "clauses": [
          "M-1",
          "E-18",
          "P-4"
        ],
        "commits": [
          "d6316be"
        ],
        "evidence": "DEVELOPMENT_PLAN.md + README.md 对照实现",
        "pending": false
      },
      {
        "id": "CHG-0097",
        "date": "2026-10-27",
        "type": "fix",
        "area": "tooling",
        "summary": "看板合并 Godot stdout/stderr 并检查退出码，显示 H5 待迁移项，增加工具回归与 CI 基线",
        "clauses": [
          "P-1",
          "P-4"
        ],
        "commits": [
          "a7f6d5a",
          "00264d2",
          "a11db09"
        ],
        "evidence": "npm run verify + npm run board",
        "pending": false
      },
      {
        "id": "CHG-0096",
        "date": "2026-10-27",
        "type": "fix",
        "area": "h5-demo",
        "summary": "存储中途写失败后优先读取内存进度，重置失败不恢复旧档，毫秒时间戳不截断；旧旁白断言改为明确迁移待办",
        "clauses": [
          "E-17",
          "E-9",
          "E-10",
          "E-13",
          "E-14"
        ],
        "commits": [
          "01b23b7",
          "ed0a15a"
        ],
        "evidence": "npm --prefix h5-demo run verify",
        "pending": false
      },
      {
        "id": "CHG-0094",
        "date": "2026-10-23",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "档案夹改回**收在打开的公文包内**：按参考图量出包口前沿，夹子缩到 210×174、以 (978,490) 为前沿锚点在包底斜向层叠（3 封步距 86/24、4 封 76/20、5 封 68/16，+7° 与包口同向）；新增 `archive_case_front.png` 包口前景层（z=45，只保留包口以下像素，alpha 1.2px 羽化、RGB 用底图渗色避免半透明黑边）压住夹子下缘，夹子才像插在包里；空白档案页同步移进包内并压在前沿之下；标题 / 成绩缩为 15px / 11px 落在每枚夹子的左上可见条；冒烟断言改为「夹子正向斜叠 + 包口前景压在夹子之上」",
        "clauses": [
          "B-5",
          "B-7"
        ],
        "commits": [
          "53d865c"
        ],
        "evidence": "npm run godot:verify → 39 脚本 0 失败 + 358 项逐值一致 + SELFCHECK_OK 75 + SMOKE_OK 104 + NAV_OK 13 + 5/5 关可通关；临时帧驱动截图 a_three / b_three_hover / c_three_pull / d_three_story / e_five / f_five_hover_back / g_five_hover_front / h_empty：3 封与 5 封包内斜叠、悬停抬起、抽信转场、空态空白档案页（截图脚本事后移除）",
        "pending": false
      },
      {
        "id": "CHG-0093",
        "date": "2026-10-23",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "按新增的 3/4 侧视参考图替换打开的公文包底图（裁掉水印并补底部桌沿后入库 `archive_case_open.png`），档案夹改为从包中抽出、在桌面斜向层叠：夹面重抠透明底、去品红边、烘焙暖调与柔和落影（`archive_folder.png`，692×572），`archive_folder.gd` 轮廓按新画布换算、待机辉光降到 0.12；`archive_screen.gd` 改为 300×245 夹子以 (520,542) 为前沿锚点、-7° 斜叠（4 封步距 74/42、5 封 62/40），标题 / 星级 / 最好成绩放大并落在左上可见区；`archive.tscn` 空白档案页移到桌面同一位置；README §4.1 B-7、§0.3 现状与验收清单改为「包停右侧、包盖立起、夹子在桌面斜叠」",
        "clauses": [
          "B-5",
          "B-7"
        ],
        "commits": [
          "dc9c016"
        ],
        "evidence": "npm run godot:verify → 39 脚本 0 失败 + 358 项逐值一致 + SELFCHECK_OK 75 + SMOKE_OK 103 + NAV_OK 13 + 5/5 关可通关；临时帧驱动截图 05 / 05b / 05c / 05d / 05e / 06：参考图公文包、3 封与 5 封层叠、空态空白档案页、悬停抬起与抽信转场（截图脚本事后移除）",
        "pending": false
      },
      {
        "id": "CHG-0092",
        "date": "2026-10-23",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "按 PDF 手稿 P4 重制公文包档案界面：ImageGen 生成俯视打开的公文包底图（包盖翻右、右侧留空白档案垛）与单张档案夹（热粉底抠透明、裁水印、烘焙投影）入库 `archive_case_open.png` / `archive_folder.png`；新建 `archive_folder.gd`，夹子轮廓归一化后直接套用信封 `menu_prop.gd` 的暖光参数（HOVER_RATE 5 / BREATH_RATE 1.76 / 四层内亮 + 三层描边 / 加色混合），悬停沿轮廓亮起呼吸并抽出抬起、移出推回，选中后 `play_pull` 抽信、合上 `play_push` 推回；`archive.tscn` / `archive_screen.gd` 重写为手稿构图：176×229 夹子按 (112,-38) 扇形斜叠，标题 / 星级 / 最好成绩落在左侧可见条，重读页添加记录行与「已完成」印章；点击后沿用 P2→P3 节拍（压暗 0.15s → 换场 0.08s → 提亮 0.35s，信纸从夹子位置 0.30 倍抽出飞至中央 → 白屏 0.22s → 退白 0.55s → 正文 / 印章 / 按钮同时渐显 0.85s），白屏下撤下包内场景、合上时恢复并推回，ESC 可合上；修正夹子 `z_index` 穿透剧情浮层的层级（StoryOverlay z=50 / WhiteFlash z=100）；README §4.1 新增 B-7 / B-8、补公文包验收清单并更新 §0.3 现状；`screen_smoke` / `nav_probe` / `screen_shot` 同步（夹子类型与负角度 / 暖光、await 抽信与合上、信纸归位 / 印章 / 任务回忆、空态零夹子；截图新增悬停与抽信帧，并把窗口置前解决后台不出帧）",
        "clauses": [
          "B-1",
          "B-2",
          "B-3",
          "B-4",
          "B-5",
          "B-6",
          "B-7",
          "B-8"
        ],
        "commits": [
          "efb9790"
        ],
        "evidence": "npm run godot:verify → 39 个脚本 0 失败 + 358 项逐值一致 + SELFCHECK_OK 75 + SMOKE_OK 103 + NAV_OK 13 + 5/5 关可通关；screen_shot 05 / 05b / 05c / 06 实机截图：P4 俯视公文包与斜叠夹页、悬停抽出并亮起暖光、抽信后无夹子残留、重读页「已完成」印章与「任务回忆」",
        "pending": false
      },
      {
        "id": "CHG-0091",
        "date": "2026-10-23",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "按 PDF 手稿重制 P3 信纸：以手稿 P3 的纸张草图为样板生成无字信纸（原参考图 `p3-letter-crop.png` 仓库内并不存在，从 PDF 第 3 页旋转裁出后作图；生成稿抠成透明底并烘焙柔和投影，入库 `letter_paper_p3.png`），界面改为暗色皮革 + 径向暗角上竖放一张撕裂 / 卷角信纸（-1° 微倾），标题与三段正文在白屏退去后**同时渐显**、点击立即显示全文，正文在信纸内滚动且以留白分隔小标题 / 段落 / 策略条目；新增自绘火漆按钮 `wax_button.gd`（不规则蜡体 / 高光 / 内圈压印 / 悬停提亮与按压缩放），与信纸分层并压在信纸下缘，文案「开始行动」，点击一步进关；「回书桌」收进信纸层（P2 不再出现常驻文字），白屏、渐显与滚动位置在离场时全部复位；`envelope.tscn` / `envelope_screen.gd` / 冒烟与截图脚本同步，README §3.5 的 E-13 / E-14 先改为手稿要求",
        "clauses": [
          "E-7",
          "E-8",
          "E-13",
          "E-14",
          "E-15",
          "E-18"
        ],
        "commits": [
          "662fda1"
        ],
        "evidence": "npm run godot:verify → SELFCHECK_OK 75 + SMOKE_OK 90（含 P3 渐显前不可见 / 火漆禁用、`_reveal_all` 后全文可见且可点、P2 无常驻返回文字）+ NAV_OK 12 + 5/5 关可通关；screen_shot 04 / 04b 实机截图：竖版信纸、书法标题、细滚动条、三段留白、火漆按钮压住下缘；05 / 06 / 07 复检无字体溢出",
        "pending": false
      },
      {
        "id": "CHG-0090",
        "date": "2026-10-23",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "注册主题字体变体：`theme_setup.gd` 此前只 `set_font` 而未 `set_type_variation`，Godot 4.7 把 `Title` / `Calligraphy` 当未知类型静默丢回 Label 正文字体，导致档案、设置与 P3 的书法标题实际全是印刷宋体；补注册后标题、返回按钮恢复毛笔手写",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "9ea8941"
        ],
        "evidence": "npm run godot:verify → 38 脚本 0 失败 + 358 项数据一致 + SELFCHECK_OK 75 + SMOKE_OK 90 + NAV_OK 12 + 5/5 关可通关；screen_shot 实机复检 01 主菜单 / 04 P3 信纸 / 05 档案 / 06 剧情 / 07 设置，书法标题均生效且无溢出",
        "pending": false
      },
      {
        "id": "CHG-0089",
        "date": "2026-10-22",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "按 PDF 手稿接通 P1→P2 连续镜头并把 P2 重制为暗底信封特写：点信封后把 P1 烘焙信封从 `menu_desk_final.png` 原样裁出（`envelope_p1_crop.png`，按 P2 轮廓遮罩取形、桌面残片以纸色修补），与 P2 信封裁片（`envelope_p2_crop.png`）挂在同一抬升架上；首页底图同步拆为 `menu_desk_clean.png`（1792×1024，信封位置留透明孔）+ 透明孔下垫 `menu_desk_fill.png`（由用户提供的补图 `7aa978f6ac87802cd48a43789a336c53.png` 转码为真 PNG 后原样入库，按同一 cover 比例绘制在底图下层，只从孔里透出桌面 / 纸 / 钢笔，抬起时不再露黑）+ 独立信封层（静止态按抬升架起点姿态摆放、与原烘焙稿逐像素对齐，点击时隐藏并由 P1 裁片原样接管，抬起后不再有黑补片），原接触阴影补片与 `envelope_shadow.png` 删除；抬升架沿用原轨迹与节奏（0.66s cubic in-out）从桌面原位移到 P2 cover 构图，抬起途中 P2 裁片不透明度 0→1、P1 裁片随后淡出完成切换，最后 P2 全幅背景 0.16s 渐显接管，全程无中间关键帧、无跨图溶解、无黑场；旧三张 AI 过渡帧 / relight 补光图 / 轮廓遮罩 / reveal 着色器全部删除；P2 改用去水印 `envelope_closeup.png`（信封常亮呼吸 + 边缘微光），点击后压暗换 `envelope_open.png`（封口上掀、封泥碎裂），白屏起场落到信纸；旧「拾起 + 旁白 + 拆封按钮」UI 作废，`narration` 文案留作 P3 素材；P3 信纸仍为过渡版，下一步按手稿重制",
        "clauses": [
          "M-1",
          "M-4",
          "M-9",
          "E-3",
          "E-6",
          "E-7",
          "E-8",
          "E-9",
          "E-10"
        ],
        "commits": [
          "bf17bf5"
        ],
        "evidence": "npm run godot:verify → 37 脚本 + 358 项数据一致 + SELFCHECK_OK 75 + SMOKE_OK 83 + NAV_OK 12 + 5/5 关可通关；静止态新装配与拆分前逐像素比对（全图均值差 0.29/0.22/0.15，差异仅信封轮廓 2px 留孔与底部补纸边）；60fps 逐帧录制检查点击前后帧差平滑（0.02 → 0.16 → 0.28 → 0.48 → …，无交接跳变）、抬起中段透明孔由底层补图透出桌面 / 纸 / 钢笔（无烘焙信封残影，孔左上角因补图墙色更暗留有细窄暗角）、P2 0.16s 渐显接管无黑场；加补图前后静止态逐帧比对均值差 ≤0.207，静置画面不变；screen_shot 02/03/03b/04 实机截图",
        "pending": false
      },
      {
        "id": "CHG-0088",
        "date": "2026-10-21",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "首页公文包可交互：热区按定稿实图重新拟合（含提手与圆弧箱盖，19 点；视口范围 x 661–1174 / y 76–557），复用道具热区脚本 `menu_prop.gd`，悬停亮起同款加色暖光与约 3.6s 一次的亮度呼吸（`glow_strength` 0.85，比信封略收）；左键点击后镜头以公文包为中心推近（1.12× / 0.30s）再进档案，过渡期间锁住三个热区；无归档时提示「档案尚未归档」但仍允许进入（M-6）",
        "clauses": [
          "M-1",
          "M-4",
          "M-6",
          "M-9"
        ],
        "commits": [
          "b91c602"
        ],
        "evidence": "tools/godot-arena.sh --static → SELFCHECK_OK 75 + SMOKE_OK 71 + NAV_OK 12；screen_shot 01e 悬停暗相 / 01e2 亮相 / 01f 推近中；箱体平均亮度 26.6→35.0（暗相→亮相）",
        "pending": false
      },
      {
        "id": "CHG-0087",
        "date": "2026-10-21",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "首页信封可交互：热区按实图边缘梯度重新拟合（四角 188,278 / 592,212 / 663,445 / 244,540），新增道具热区脚本 `menu_prop.gd` —— 悬停时轮廓叠三层加色柔光并贴合纸边，纸面以四层内填做约 3.6s 一次的亮度呼吸（与边缘光同相，光晕整体提亮约三成），移出熄灭；左键点击后镜头以信封为中心推近（1.12× / 0.30s）再进入信封界面，过渡期间锁住三个热区与手型光标；全通关仍只提示、不推近（M-5）",
        "clauses": [
          "M-1",
          "M-4",
          "M-5",
          "M-9"
        ],
        "commits": [
          "0c1c9d2"
        ],
        "evidence": "tools/godot-arena.sh --static → SELFCHECK_OK 75 + SMOKE_OK 67 + NAV_OK 12；screen_shot 01c 悬停暗相 / 01c2 亮相 / 01d 推近中；纸面平均亮度 R 150→169（暗相→亮相）",
        "pending": false
      },
      {
        "id": "CHG-0086",
        "date": "2026-10-21",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "首页齿轮设置入口可交互：从定稿美术按实图中心裁出羽化同心叠层 `menu_gear_overlay.png`（静止态与底图逐像素重合），悬停时齿轮 ±2.9° 往复微转、暖光淡入并叠 12 段缓转刻度环，移出复位；叠层为 160×160（内容整体上移 3px 使圆心落到贴图中心，齿尖外留 13–20px），热区同步校正为中心 (1182.1, 53.6)、半径 50；左键仍进设置",
        "clauses": [
          "M-8",
          "M-9"
        ],
        "commits": [
          "a787b88"
        ],
        "evidence": "tools/godot-arena.sh --static → SMOKE_OK 60 + NAV_OK 12；screen_shot 01b 悬停截图；静止态与无叠层底图逐像素对比 max=1（screen_shot 固定机位后拍摄）",
        "pending": false
      },
      {
        "id": "CHG-0085",
        "date": "2026-10-21",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "首页按定稿摄影稿重绘：`p1-desk-final` 去水印后作为全幅美术 `menu_desk_final.png`，删除旧的程序化书桌 / 信封 / 公文包绘制与标题、设置/退出常驻控件；改为贴合信封、公文包、齿轮轮廓的三个 Area2D 热区，保留点信封进信封界面、点公文包进档案、点齿轮进设置与全通关提示；`World` 整体承担指针微视差",
        "clauses": [
          "M-1",
          "M-2",
          "M-7",
          "M-8",
          "M-9"
        ],
        "commits": [
          "303a6dd"
        ],
        "evidence": "tools/godot-arena.sh --static → SELFCHECK_OK 75 + SMOKE_OK 53 + NAV_OK 12；screen_shot 的 01_main_menu 实机截图与定稿逐项比对（构图 / 标题 / 齿轮 / 道具 / 钢笔位置一致）",
        "pending": false
      },
      {
        "id": "CHG-0084",
        "date": "2026-10-18",
        "type": "fix",
        "area": "h5-demo",
        "summary": "那/哪/难 保留曲线与错切，「内/陌」按用户要求回退：font-compose 新增 pick.curve（41 点折线拆逐段凸梯形）、pick.side:left（保留曲线左侧）与 shearY（竖向错切压平横画）；「那」从「挪」沿扌与那之间的白缝切出，仅在连笔处穿过黑色；「哪」= 口 + 那；「难」= 又 + 焦隹 0.62 + shearY 0.10；「内」回退到 冂 + 人；「陌」回退到 邝 #0/#2 + 百（左耳刀切法保留未启用）",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "ea82e69"
        ],
        "evidence": "node --test tests/font.test.js → 14/14；npm test → 65 通过；npm run font:audit → H5 647/647 + Godot 628/628；font-preview 420px 与 22px 混排逐字复核；npm run godot:verify 全绿",
        "pending": false
      },
      {
        "id": "CHG-0083",
        "date": "2026-10-18",
        "type": "fix",
        "area": "h5-demo",
        "summary": "font-repair 把 head.created/modified 从 Date.now() 改为固定时间戳（2026-10-18）：否则每次 font:all 都会改 fixed/comp/subset 字节，Godot .import 与「两端子集逐字节一致」测试无谓失效；现在连续两次 font:all 的 fixed/comp/subset sha256 完全相同",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "d874b84"
        ],
        "evidence": "连跑两次 npm run font:all → 三个 sha256 逐项 diff 无差异；npm test → 65 通过；npm run font:check / font:audit 全绿",
        "pending": false
      },
      {
        "id": "CHG-0082",
        "date": "2026-10-18",
        "type": "docs",
        "area": "docs",
        "summary": "字体文档与看板同步：重写 h5-demo/docs/FONT.md（v2 补字方案、1.20 MB 子集、font:audit、两端共用、排错表）、更新 H5/Godot 两份 README 与 css/style.css 头注释；board/status.js 的 G-4 由 partial 改为 done，字体风险/下一步/测试数字改为现场结果",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "936b255"
        ],
        "evidence": "node tools/board-gen.js + npm run track:check；文档数字逐条对照 font:audit / godot:verify / npm test 输出",
        "pending": false
      },
      {
        "id": "CHG-0081",
        "date": "2026-10-18",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "书法体改为「子集入库、开箱可用」：把 H5+Godot 共用的 1.20 MB subset.ttf 与 .import 侧车放进 cipher-1958-demo/assets/fonts（完整 comp/fixed/raw 仍不入库），fonts.gd 候选表首选 subset；新机器 clone 后不再需要手动拷 6.5 MB 字体，G-4 不再因缺资产失败",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "1c6420f"
        ],
        "evidence": "临时移走 comp/fixed/raw、只留 subset → tools/godot-arena.sh --static → SELFCHECK_OK 75 项 + SMOKE_OK 49 + NAV_OK 12；恢复完整字体后 npm run godot:verify 全绿（静态 75 + 358 项逐值一致 + 5/5 关）",
        "pending": false
      },
      {
        "id": "CHG-0080",
        "date": "2026-10-18",
        "type": "feat",
        "area": "tooling",
        "summary": "新增字体覆盖审计 font-audit.js：扫描 H5（复用 font-manifest 的 visibleText）与 Godot 原型 .gd/.tscn 里**真正会渲染**的字符串（跳过注释、print/push_*/assert、RegEx.create_from_string、资源路径），逐码点核对字体；font-subset.js 改为把 Godot 可见字一并纳入子集（archive 的「成绩」、settings 的「素净」不再缺），font:all 末尾自动跑 audit，新增 font:audit / font:verify / tests/font.test.js",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "bdef947"
        ],
        "evidence": "npm run font:all → 子集 1129 字形 / 1.20 MB、audit 两端 0 缺字；npm test → 65 通过；node tools/font-audit.js --godot-only 在 debug 目录被排除后 628/628",
        "pending": false
      },
      {
        "id": "CHG-0079",
        "date": "2026-10-18",
        "type": "fix",
        "area": "h5-demo",
        "summary": "font-compose v2：16 个缺字改为优先取同款字体的**独立部件**，修掉 v1 的裁切痕与结构错误——捏 = 提 #0 的独立扌 + 独立字呈（v1 是打上斜切的扌 + 日/土，右半结构也错）、能 = 熊去四点底、难 = 又 + 焦去四点底的隹、你 = 什 #8 的独立亻 + 尔、内 = 冂 + 人、陌 = 阳 #1/#5 的阝 + 百；补字规格注释写明「优先整轮廓，区域裁切只作最后手段」",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "ea82e69"
        ],
        "evidence": "node --test tests/font.test.js → 14/14；npm run font:audit → H5 647/647 + Godot 628/628；font-preview --grid 逐字复核，捏/能/难/你/内/陌均无断口；npm run godot:verify → 静态 75/75 + 冒烟 49 + 导航 12 + 5/5 关可通关",
        "pending": false
      },
      {
        "id": "CHG-0078",
        "date": "2026-10-17",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "书法体候选首位换成「郭沫若书法字体-comp.ttf」（fonts.gd），同步 comp.ttf 的 .import 侧车入库（字体二进制按惯例不入库，手动拷贝）",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "4d5d951"
        ],
        "evidence": "npm run godot:verify 全绿（静态 + 358 项逐值比对 + 5/5 关可通关）",
        "pending": false
      },
      {
        "id": "CHG-0077",
        "date": "2026-10-17",
        "type": "feat",
        "area": "h5-demo",
        "summary": "拼字补字工具链 font-compose.js：从郭沫若书法字体自身提取部件（整字形 / 按轮廓索引 / 矩形与任意凸多边形裁切，二次曲线压平后沿笔画缝隙裁剪）拼出 demo 用到的 16 个缺字（你内哪年拿捏木泥目磨能蘑那陌难☰，规格在 font-compose.spec.js），生成「郭沫若书法字体-comp.ttf」（追加 16 字形，重建 glyf/loca/hmtx/cmap/maxp/head，自检含整文件校验和）；配套零依赖 PNG 预览渲染器 font-preview.js（不经过浏览器，所见即字体数据）；font:all 改为 repair→compose→subset→manifest",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "4d5d951"
        ],
        "evidence": "npm run font:check → 5839 码点、demo 用字 742/742 全覆盖；npm run verify 全绿；font-preview.js 逐字截图复核（捏的扌竖裁切痕已定位，多边形裁切迭代进行中）",
        "pending": false
      },
      {
        "id": "CHG-0076",
        "date": "2026-10-17",
        "type": "fix",
        "area": "h5-demo",
        "summary": "font-subset.js 解析 simple glyph 时 y 坐标的 same/positive 标志位误用 0x10（那是 x 的位），正确是 0x20：此前带符号短 y 增量全部解码反号，「密」字解析出 yMax=440113（头部声明 201）；修复后逐字形与头部 bbox 一致",
        "clauses": [],
        "commits": [
          "596e47f"
        ],
        "evidence": "hexdump 独立核对「密」字形头（00 1f 00 25 ff f8 00 db 00 c9）+ 修复后 font:check 通过",
        "pending": false
      },
      {
        "id": "CHG-0075",
        "date": "2026-10-15",
        "type": "docs",
        "area": "docs",
        "summary": "README §4.1 新增 B-6：剧情重读界面提供「任务回忆」入口、位置在「下一页 / 合上」一排下方正中、只服务已通关关卡",
        "clauses": [
          "B-6"
        ],
        "commits": [
          "93c702b"
        ],
        "evidence": "两端实现（CHG-0073 / CHG-0074）按该条款落地",
        "pending": false
      },
      {
        "id": "CHG-0074",
        "date": "2026-10-15",
        "type": "feat",
        "area": "h5-demo",
        "summary": "与 CHG-0073 同源的 H5 端：剧情浮层 story-foot 下方加居中「任务回忆」按钮（data-action=story-replay，i18n 中英：任务回忆 / Relive the mission），点击 beginLevel(StoryOverlay.level) 重进对应关卡（beginLevel 按 E-18 清场）",
        "clauses": [
          "B-6"
        ],
        "commits": [
          "93c702b"
        ],
        "evidence": "h5 `--test` → 51 通过 0 失败（含 i18n 双语键完整性校验）；浏览器实测：归档两封 → 档案点开第 2 封 → 浮层出现「任务回忆」（位于翻页排下方正中）→ 点击真进第 2 关且浮层按 E-18 撤净",
        "pending": false
      },
      {
        "id": "CHG-0073",
        "date": "2026-10-15",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "档案「任务回忆」：剧情重读浮层在「下一页 / 合上」一排下方正中新增「任务回忆」按钮（archive.tscn ReplayRow>StoryReplay），点击经 Game.start_level 重进该封对应关卡——档案只收已通关密信（B-3），入口天然只服务已通关关卡",
        "clauses": [
          "B-6"
        ],
        "commits": [
          "93c702b"
        ],
        "evidence": "端到端导航新增 5 项（只归档第 2 封时档案恰好一份 → 点开浮层可见 → 任务回忆按钮存在且可见 → 点击后真进第 2 关）：NAV_OK 12 项；tools/godot-arena.sh 全量复跑无回归",
        "pending": false
      },
      {
        "id": "CHG-0072",
        "date": "2026-10-15",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "「最后一发」探针在判负后仍继续钉投射物：phase 翻成 lost 后 _finish 的清场会释放 restless，循环剩余迭代对已释放对象赋 global_position，自检日志带引擎报错（在装字体的机器上做合并验证时暴露）；现两个循环在 phase 离开 settling 即跳出，探针断言语义不变",
        "clauses": [],
        "commits": [
          "fac5f82"
        ],
        "evidence": "tools/godot-arena.sh → SELFCHECK_OK 72 项且 selfcheck.log 无 SCRIPT ERROR",
        "pending": false
      },
      {
        "id": "CHG-0071",
        "date": "2026-10-15",
        "type": "chore",
        "area": "board",
        "summary": "回填 CHG-0051~0055 与 CHG-0064~0070 提交号；看板同步框架界面美术位图落地（原型事实改为 33 脚本 / 12 场景，美术进度 40→60，M-8 / E-13 / G-5 说明按两端实况改写）",
        "clauses": [],
        "commits": [
          "5ba11e6"
        ],
        "evidence": "node tools/changelog-check.js + node tools/board-gen.js",
        "pending": false
      },
      {
        "id": "CHG-0070",
        "date": "2026-10-15",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "设置界面接位图：回纹长信纸 + 铜钱 / 玉珠滑杆抓钮 + 「清空读信记录」右对齐避让兰草水墨；主题层按钮全换毛边纸条位图（Button 四态 + OptionButton + 确认框，滑杆轨道补 6px 可见高度、按下字体色压深）——毛边纸条预缩 320×96 后小高度按钮九宫格不再退化",
        "clauses": [
          "M-8",
          "G-3",
          "G-5"
        ],
        "commits": [
          "8c84abd"
        ],
        "evidence": "07_settings.png + option_state_debug 四状态截图复核",
        "pending": false
      },
      {
        "id": "CHG-0069",
        "date": "2026-10-15",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "档案界面接位图：桌面背景 + 皮革内衬 + 信纸剧情页；修掉「Button.flat=true 不绘制 normal 样式盒」导致档案夹卡片在皮革底上整体隐形的问题",
        "clauses": [
          "B-1",
          "B-2",
          "G-5"
        ],
        "commits": [
          "c7f183a"
        ],
        "evidence": "05/06 截图复核：档案夹卡片在皮革上可见、剧情页可翻页",
        "pending": false
      },
      {
        "id": "CHG-0068",
        "date": "2026-10-15",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "信封界面接位图：书桌背景 + 信纸面板换真信纸位图（撕裂边缘为位图本体，九宫格边距避开撕边，正文边距避开墨迹边框），返回按钮同走主题样式",
        "clauses": [
          "E-3",
          "E-13"
        ],
        "commits": [
          "871647e"
        ],
        "evidence": "02/03/04 三态截图复核：拾起 / 旁白 / 密信三段式均落在信纸位图上",
        "pending": false
      },
      {
        "id": "CHG-0067",
        "date": "2026-10-15",
        "type": "ui",
        "area": "cipher-1958-demo",
        "summary": "主界面接 AI 书桌位图背景（Desk.desk_texture），设置 / 退出按钮改走主题统一的毛边纸条样式（删除场景内局部 stylebox 覆写）",
        "clauses": [
          "M-1",
          "M-2",
          "M-4"
        ],
        "commits": [
          "e2743ec"
        ],
        "evidence": "01_main_menu.png 对照 vibe_images/main_menu.png：构图 / 双道具 / 书法标题 / 右下双按钮一致",
        "pending": false
      },
      {
        "id": "CHG-0066",
        "date": "2026-10-15",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "新增两个调试场景：screen_shot.tscn（主界面 / 信封拾起 / 旁白 / 密信 / 档案 / 档案剧情 / 设置共七张现场截图，落 user://screen_shots/，供美术复核）与 option_state_debug.tscn（OptionButton 常态 / 悬停 / 按下 / 聚焦四状态隔离渲染，排查主题样式盒退化用）",
        "clauses": [],
        "commits": [
          "e575008"
        ],
        "evidence": "七张截图人工逐屏复核；隔离场景复现并验证了「撕边毛边超出九宫格边距导致小按钮退化成一条线」",
        "pending": false
      },
      {
        "id": "CHG-0065",
        "date": "2026-10-15",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "道具与书桌接位图钩子：prop.gd 新增 figure_texture 出口（等比 contain、底边对齐锚点；碰撞盒推迟到 setup() 之后按最终 figure_size 建造；位图道具的落地影改用径向渐变椭圆 GradientTexture2D，替代程序化时代的同心圆 + 色块），envelope_prop 绑火漆 / 空信封两态位图，briefcase_prop 绑公文包位图，desk.gd 的 desk_texture 分支保留指针视差",
        "clauses": [
          "M-2",
          "M-5",
          "E-3"
        ],
        "commits": [
          "561a00e"
        ],
        "evidence": "npm run godot:verify → 33 脚本 0 失败 + 357 项逐值一致 + SMOKE_OK 49 + NAV_OK 7 + 5/5 关可通关；位图道具阴影经 01/02/03 截图复核",
        "pending": false
      },
      {
        "id": "CHG-0064",
        "date": "2026-10-15",
        "type": "feat",
        "area": "art",
        "summary": "框架界面美术位图全套（AI 生成 + tools/asset_prep.py 处理管线）入 cipher-1958-demo/assets/art：书桌背景、火漆信封 / 空信封、压印「档案」公文包、撕裂信纸、回纹长信纸、皮革内衬、毛边纸条按钮（预缩 320×96 供九宫格）、铜钱与玉珠滑杆抓钮共 10 张；管线负责去右下角水印、白底 / 品红底抠透明（角落采样背景色 + 距离渐变 + 去溢色）、按 alpha 包围盒自动裁剪与预缩",
        "clauses": [
          "G-2",
          "G-3",
          "G-5"
        ],
        "commits": [
          "e7d4d7e"
        ],
        "evidence": "scenes/debug/screen_shot.tscn 现场截图七张逐屏复核（user://screen_shots/）",
        "pending": false
      },
      {
        "id": "CHG-0063",
        "date": "2026-10-15",
        "type": "feat",
        "area": "h5-demo",
        "summary": "与 CHG-0062 同源的 H5 端：Simulation.reset 加三面静态墙（与地面同参数：钢材质、restitution 0.05、friction 0.85），sweepProjectiles 出界回收保留作兜底",
        "clauses": [],
        "commits": [
          "93c702b"
        ],
        "evidence": "tests 新增「满力斜射不飞出边界」用例（逐帧跟踪 0≤x≤1280、y≥0），「装载刚体数量」断言同步为 地面 1 + 墙 3 + 构件；h5 `--test` → 51 通过 0 失败；level-check 全量 → 5/5 可通关",
        "pending": false
      },
      {
        "id": "CHG-0062",
        "date": "2026-10-15",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "世界边界：level.gd 新增 _setup_walls——左右墙（100 厚、贴世界外沿、纵贯 -2000~2720）+ 天花板（与地面同宽、贴 y=0），构件 / 投射物 / 目标不再飞出摄像机范围（1280×720）；_recycle_out_of_bounds 保留作兜底",
        "clauses": [],
        "commits": [
          "93c702b"
        ],
        "evidence": "静态自检新增 2 项边界探针（满力斜上打一颗投射物，逐帧断言 0≤x≤1280 且 y≥0）；tools/godot-arena.sh → SELFCHECK 72/74（未过 2 项仅缺未入库书法字体）+ SMOKE_OK 49 + NAV_OK 12 + 5/5 关可通关全部 tries:1（1120/1560/1840/2210/2930，加墙前后逐分一致）；tools/godot-check.sh → 31 脚本 0 失败",
        "pending": false
      },
      {
        "id": "CHG-0061",
        "date": "2026-10-15",
        "type": "fix",
        "area": "h5-demo",
        "summary": "与 CHG-0060 同源的 H5 端：checkSettled 里最后一发（shotsLeft<=0）不走 noProjectile 捷径、等 isWorldQuiet(0) 才结算（阈值收严为 0；settle() 会把接触中速度 <3.2 的刚体精确归零，阈值 0 等得到真静止），LAST_SHOT_TIMEOUT=60 超时兜底；autoShot 默认等待上限按是否最后一发取 SHOT_TIMEOUT/LAST_SHOT_TIMEOUT+2",
        "clauses": [],
        "commits": [
          "cb8f575"
        ],
        "evidence": "tests/levels.test.js 新增「最后一发等全场静止才判负」用例（钉住一个持续运动的构件：2 秒不判负、flightTime=61 后强制 lost）；h5 `--test` → 50 通过 0 失败；level-check 全量 → 5/5 可通关；godot-parity → 358 项逐值一致",
        "pending": false
      },
      {
        "id": "CHG-0060",
        "date": "2026-10-15",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "最后一发不再提前判负：原先投射物一消失（no_projectile）就走 0.25s 静息捷径结算，最后一发投出后若目标没碎但结构已失稳，会慢慢压垮却在慢半拍的目标倒下前先判负；现最后一发（shots_left==0）不走该捷径，且「静止」按字面判定：构件阈值 0（缓慢倾塌的构件线速度可能长期低于 REST_SPEED=26，按 26 判定会把还在倒的结构误当静止——首版修复仍漏判，故收严为 0，引擎确认 sleeping 或速度精确归零才算静止；投射物 can_sleep=false 永不睡着，仍按 26 判定，否则每次失败都要干等 60 秒兜底），并新增 LAST_SHOT_TIMEOUT=60s（两端常量，parity 已登记比对）——最后一发投出 1 分钟后仍有物体在运动则强制结算；连带把 auto_play 单发等待上限 40s→65s、帧预算 4000→8000（最后一发最长可结算 60 秒）",
        "clauses": [],
        "commits": [
          "cb8f575"
        ],
        "evidence": "静态自检新增 2 项「最后一发」探针（钉一颗永远静不下来的投射物：1 秒内不判负、flight_time 抬过 60s 后强制判负；探针前后快照/恢复 Save.data）；tools/godot-arena.sh → SELFCHECK 70/72（未过 2 项仅缺未入库书法字体）+ SMOKE_OK 49 + NAV_OK 7 + 5/5 关可通关全部 tries:1（1120/1560/1840/2210/2930）；tools/godot-check.sh → 31 脚本 0 失败；阈值 0 下故意三发全丢的失败局 9 秒内完成结算（构件会正常睡着，不会死等 60 秒兜底）",
        "pending": false
      },
      {
        "id": "CHG-0059",
        "date": "2026-10-15",
        "type": "fix",
        "area": "h5-demo",
        "summary": "与 CHG-0058 同一调参的 H5 端：materials.js 木板 hp/threshold/damageScale 与校徽密度同步（0.0050），docs/LEVEL_DESIGN.md 材质表与手感描述同步；调参后第 2/3/4/5 关参考路径失效，束搜重搜：2 关 65°/1 一发、3 关加 40°/1 补射、4 关改 27.5°/1→40°/1、5 关 55°/1→50°/0.873→70°/1→37.5°/0.936 四发；level-check 默认束宽 3→12（木头变脆后第 5 关通关分支早期得分不占优，束宽 3~8 会把它剪掉）",
        "clauses": [],
        "commits": [
          "2df3af5"
        ],
        "evidence": "h5 `--test` → 49 通过 0 失败（含更新后的四关 REFERENCE_PATHS 通关断言）；level-check 全量（默认参数）→ 5/5 可通关；godot-parity → 357 项逐值一致",
        "pending": false
      },
      {
        "id": "CHG-0058",
        "date": "2026-10-15",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "手感调参：木板更易碎（hp 620→400、阈值 120→100、伤害系数 0.24→0.30，满力直击可一发放倒木柱、坍塌余波也能压断木件），校徽减重（密度 0.0075→0.0050，远投命中木结构更利落）；连带把 auto_play 的「重开后等 12 个物理帧再出手」固化（不等待时同一参考路径在不同尝试里会走出两种结果——刚体堆叠对初始微扰敏感，实测开火瞬间结构存在 ~0.007px/0.0001rad 微差），并重搜三关参考路径：第 1 关 27°→30°/0.9、第 3 关 27°/1.0→30°/0.9（旧路径在新材质下只剩五成把握，新路径取邻域全绿的安全点）、第 5 关改 45°/0.9 一发（越过钢板顶端直击木架，梁塌四面靶标全落，2930 分 3 星，5 个新进程逐分一致；旧 42°/0.95 在新初始时序下失稳——同一发两次尝试 1770/1270，邻域 ±2°/±0.03 全变，弃用）",
        "clauses": [],
        "commits": [
          "2df3af5"
        ],
        "evidence": "tools/godot-arena.sh 连跑 → 5/5 关可通关且全部 tries:1（1120/1560/1840/2210/2930）；test_runner 材质公式断言同步为新阈值/系数；godot-parity → 357 项逐值一致",
        "pending": false
      },
      {
        "id": "CHG-0057",
        "date": "2026-10-15",
        "type": "fix",
        "area": "h5-demo",
        "summary": "与 CHG-0056 同源的 H5 端：fixedStep 里 processImpacts 之后立即检查 targetsRemaining()==0 → win()，胜利不再等下一发（两端行为一致）",
        "clauses": [],
        "commits": [
          "2df3af5"
        ],
        "evidence": "tests/levels.test.js 新增「结算时序」用例（ready 阶段摧毁全部目标 → 立即 won、shotsUsed=0）；h5 `--test` → 49 通过 0 失败",
        "pending": false
      },
      {
        "id": "CHG-0056",
        "date": "2026-10-15",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "目标全碎立即结算，不再等下一发：上一发的余波可能在回到 ready 之后才压碎最后一处设施（结构失稳是持续过程），原先胜负只在 _end_shot 判定，玩家必须再多投一发才结算；现 _physics_process 每帧检查 targets_left()==0 即 _win（targets_total>0 防止空关卡误判）；连带修 restart() 不干净：旧构件 queue_free 帧末才生效，新旧刚体曾在同一空间叠一个物理步互相推挤（HUD 手动重开也中招），现 clear 后隔一个物理帧再 spawn（仅重开时隔帧，首次装载同步生成、自检探针装完即可断言），空窗期先把 targets_total 清零防误触发",
        "clauses": [],
        "commits": [
          "2df3af5"
        ],
        "evidence": "静态自检新增 2 项立即结算探针（ready 阶段直接销毁全部目标物、不出手，断言 phase==won；探针前后快照/恢复 Save.data 不污染真实存档）；tools/godot-arena.sh → SELFCHECK 68/70（未过 2 项仅缺未入库书法字体）+ SMOKE_OK 49 + NAV_OK 7；tools/godot-check.sh → 31 脚本 0 失败",
        "pending": false
      },
      {
        "id": "CHG-0055",
        "date": "2026-10-15",
        "type": "fix",
        "area": "h5-demo",
        "summary": "与 CHG-0054 同一钢材改动的 H5 端：materials.js 钢密度 0.00160 → 0.00780（两端材质表逐值一致的硬性要求），docs/LEVEL_DESIGN.md 材质表同步；钢材变重后第 5 关旧参考路径 [[42.5,0.936]×2]（靠掀翻钢板）失效，束搜（33 角度 × 12 力度 × 束宽 5）找到新路径 55°/1 → 35°/1 → 57.5°/1 并更新 tests/levels.test.js 的 REFERENCE_PATHS",
        "clauses": [],
        "commits": [
          "e6c245d"
        ],
        "evidence": "h5 `--test` → 48 通过 0 失败（含更新后的参考路径通关断言，得分 2250、1 星、确定性复跑一致）；level-check 全量 → 5/5 可通关；godot-parity → 357 项逐值一致",
        "pending": false
      },
      {
        "id": "CHG-0054",
        "date": "2026-10-15",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "修两个玩法表现缺陷：①投射物飞行中不可见——projectile.gd 此前只有拖尾没有本体，补 _draw 调 MaterialArt.draw_emblem 画金底红环五角星校徽（与 H5 renderer 同一造型）；②钢材过轻易被掀翻——钢密度 0.00160 → 0.00780（对齐现实钢木比 ≈13×，也与金属校徽 0.0075 同量级），满力平射只晃动 ≤2.2° 并自行回正，符合第 5 封「打不穿、得绕过去」的设计；连带修 block.gd 撞击上报：原先用自身 Δv（J/m）估相对接近速度，重物被打时自身速度变化极小（满力命中钢板自身 Δv≈37px/s），撞击反馈被阈值吞掉，现改用求解前接触点相对速度沿法向投影（实测上报 266.6px/s）；钢材变重后第 5 关旧参考路径（靠掀翻钢板）失效，重搜并固化 42°×(0.95/0.85/0.92/0.95) 四发（与关卡行动建议「同角度变力度补射」一致）",
        "clauses": [],
        "commits": [
          "e6c245d"
        ],
        "evidence": "静态自检新增物理行为探针（满力平射 34×220 钢板：命中见证、impacted 信号、转角 <12°、位移 <40px，共 3 项）；tools/godot-arena.sh → SELFCHECK 66/68（未过 2 项仅缺未入库书法字体）+ SMOKE_OK 49 + NAV_OK 7 + 5/5 关可通关（1120/1560/2080/2120/2270，第 5 关新路径三次复跑逐分一致）；godot-parity → 357 项逐值一致；tools/godot-check.sh → 31 脚本 0 失败",
        "pending": false
      },
      {
        "id": "CHG-0053",
        "date": "2026-10-15",
        "type": "fix",
        "area": "cipher-1958-demo",
        "summary": "修两个只有真机玩才暴露的导航缺陷：①信封界面根节点被存成 visible=false，从书桌点开信件后桌面与信封整体不可见（「点了没有阅读内容」），界面脚本从未 show()；②关卡的 request_quit 信号无人接收，结算与暂停菜单的「回到书桌」点了没反应——现由关卡在作为根场景运行时自己落实跳转（Game.goto(\"menu\")），被自检实例化成子节点时只转发不切场景，并给 _finish 的 0.7 秒等待补上 HUD 有效性判断（退出打通后这个窗口期才真实存在）；顺带把 Game.current_scene_name 从「读从未有人设置的 meta（恒退化为 menu）」改为按 scene_file_path 反查 SCENES 表",
        "clauses": [
          "E-3",
          "E-6",
          "E-14"
        ],
        "commits": [
          "e6c245d"
        ],
        "evidence": "新增端到端导航自检 scenes/debug/nav_probe.tscn（真实走 Game.goto：关卡→书桌→信封→书桌，共 7 项）：先把两个 bug 改回去验证探针确实变红（NAV_FAIL 2/7，恰好命中这两项），修复后 tools/godot-arena.sh → SELFCHECK 62/64（未过 2 项仅缺未入库书法字体）+ SMOKE_OK 49 项（新增 4 项回归断言：信封界面与道具可见、退出信号转发）+ NAV_OK 7 项 + 5/5 关可通关（1120/1560/2080/2120/2930，与修复前逐分一致）；tools/godot-check.sh → 31 脚本 0 失败；godot-arena.sh 的 --static 与 board-gen.js / board.js 同步接入导航段",
        "pending": false
      },
      {
        "id": "CHG-0052",
        "date": "2026-10-15",
        "type": "chore",
        "area": "board",
        "summary": "静态自检未通过时不再只报「0 项」：board-gen.js 解析 `SELFCHECK_FAIL 2/64` 并带出具体未过项，board.js 渲染成「62/65 项 + 逐条 ✗」；同时校正 status.js 中与仓库实况不符的条目——Godot 原型 18 脚本/8 场景改为 30/9，删除「关卡场景仍待换成 C1958Simulation」「settings 路径缺陷待修」「Godot 两端仍无旁白与三段式」等已完成项，G-4 由「已达标」记为「部分达标」（6.5 MB 字体有意不入库、代码路径两端均已就绪，但不放字体的机器上静态自检红 2 项且标题退回楷体，取回步骤见 cipher-1958-demo/README.md），风险与下一步补入「交付包需带字体」与「本机无 Node 运行时」两项；第 5 封在 Windows 上比 macOS 少 90 分（2930 vs 3020）记为待复核",
        "clauses": [
          "G-4"
        ],
        "commits": [
          "e6c245d"
        ],
        "evidence": "node tools/board-gen.js → 终端显示「静态 62/65 项通过，未通过：✗ 书法字体未能加载（G-4 标题必须用书法体）；✗ 主题里的 Calligraphy 变体不是书法体」；浏览器复核 board/index.html → 契约达标率随之变化、事实卡显示「✗ 62/65 项」并列出两条未过项；node --check board/status.js 通过",
        "pending": false
      },
      {
        "id": "CHG-0051",
        "date": "2026-10-15",
        "type": "fix",
        "area": "tooling",
        "summary": "让整条校验链在 Windows + Godot 4.7.2 上跑通：新增 tools/godot-bin.sh 统一解析 Godot 位置（$GODOT_BIN → 仓库根 .godot-bin（本机文件、不入库）→ PATH → macOS .app），godot-check.sh 去掉 BSD `stat -f` 与「--check-only 退出码恒为 0」两条只在 macOS 成立的假设、判定改为先看报错文本再看退出码，board-gen.js 共用同一套 .godot-bin 约定、去掉 shell:true 拼接（可执行路径带空格会被 cmd.exe 从空格处截断）",
        "clauses": [],
        "commits": [
          "e6c245d"
        ],
        "evidence": "Windows 实测：godot-check.sh → 30 个脚本 0 失败，第一轮 14 个只因裸上下文认不到 autoload 名而交第二轮复核；反面用例（故意把 `-> int` 返回成 String）仍能报出 `res://...:4` 且退出码 1；godot-arena.sh → SMOKE_OK 45 项 + 5/5 关可通关（1120/1560/2080/2120/2930）；changelog-check → 44/44；godot-parity → 357 项逐值一致；h5 `--test` → 48 通过 0 失败、level-check → 5/5",
        "pending": false
      },
      {
        "id": "CHG-0050",
        "date": "2026-10-15",
        "type": "feat",
        "area": "cipher-1958-demo",
        "summary": "加无渲染自检：test_runner.gd（静态 65 项：书法字体能否排汉字、五封密信数据与 E-8 旁白红线、材质三公式、逐场景实例化）、screen_smoke.gd（界面冒烟 45 项：点道具 / 切三态 / 翻档案 / 拉滑块 / 暂停 / 结算，并守住 E-18「离开要撤净」）、auto_play{,_scene}.gd（按脚本发射推到结算，走与玩家手打相同的公开接口）与 selfcheck/arena.json 参考路径",
        "clauses": [
          "E-18",
          "B-5",
          "M-5",
          "M-6",
          "T-1"
        ],
        "commits": [
          "c315959"
        ],
        "evidence": "tools/godot-arena.sh --static → SELFCHECK_OK 65 项 + SMOKE_OK 45 项；五关可通关性 5/5",
        "pending": false
      },
      {
        "id": "CHG-0049",
        "date": "2026-10-15",
        "type": "refactor",
        "area": "cipher-1958-demo",
        "summary": "重建全局路由 / 存档 / 程序化音效三个 autoload：Game（场景路由与兜底、当前密信读写、5.2 包装措辞的唯一出处）、Save（版本化存档、损坏回退、成绩取最好值、队首推导）、Sfx（AudioStreamWAV 现场合成的十二种音效，不引入音频文件），并删除手写 mulberry32 的 core/util.gd",
        "clauses": [
          "E-2",
          "E-16",
          "E-17",
          "M-5",
          "M-6",
          "T-1"
        ],
        "commits": [
          "24ded9c"
        ],
        "evidence": "tools/godot-arena.sh 的界面冒烟逐条验证队首推导 / 存档写回 / 音量跟随；node tools/godot-parity.js 守住与 H5 同源的玩法常量",
        "pending": false
      },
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
          "f67e59e"
        ],
        "evidence": "node tools/board-gen.js → 终端多出一行「Godot 自检 : 静态 65 项 · 冒烟 45 项 · 与 H5 逐值一致 357 项」，board/generated.js 的 godotChecks 字段齐全",
        "pending": false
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
          "3b5bd39"
        ],
        "evidence": "cipher-1958-demo/README.md 与 scripts/core/fonts.gd 的候选表 / tools/godot-arena.sh 的命令行逐条对照",
        "pending": false
      },
      {
        "id": "CHG-0046",
        "date": "2026-10-15",
        "type": "fix",
        "area": "tooling",
        "summary": "修掉看板旧账里记的缺陷：设置入口指向不存在的 scenes/settings.tscn（现为 scenes/menu/settings.tscn，且由 Game.SCENES 统一登记）",
        "clauses": [],
        "commits": [
          "4cabaf9"
        ],
        "evidence": "scripts/core/game.gd 的场景表 + 静态自检里 settings.tscn 实例化通过",
        "pending": false
      },
      {
        "id": "CHG-0045",
        "date": "2026-10-15",
        "type": "feat",
        "area": "tooling",
        "summary": "新增 Godot 端自检入口：tools/godot-arena.sh（编排静态自检 + 界面冒烟 + 5 关可通关性，可 --static / --level / --shots）与 tools/godot-parity.js（把 H5 的 JS 数据源与 Godot 的 GDScript 数据源都解析出来逐值比对材质/关卡布局/叙事文本/玩法常量），并给 tools/godot-check.sh 补上「autoload 单例名」的误报豁免",
        "clauses": [],
        "commits": [
          "e959799"
        ],
        "evidence": "node tools/godot-parity.js → 357 项逐值一致；tools/godot-arena.sh → SELFCHECK_OK 65 项 + SMOKE_OK 45 项交互 + 5/5 可通关；tools/godot-check.sh --project cipher-1958-demo → 26 脚本 0 失败",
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
          "190d67b"
        ],
        "evidence": "tools/godot-arena.sh 的静态自检断言（字体加载成功 + 「密」字有实际宽度 + 主题变体指向书法体）",
        "pending": false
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
          "ac2525c"
        ],
        "evidence": "scripts/art/{desk,backdrop,material_art}.gd 的 texture 分支 + scripts/data/materials.gd 的 texture 字段",
        "pending": false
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
          "b5fb28c"
        ],
        "evidence": "tools/godot-arena.sh 全绿 + scripts/debug/test_runner.gd 逐场景实例化检查（含「信封界面初始态必须是拾起」「第 1 封构件数 4」等断言）",
        "pending": false
      },
      {
        "id": "CHG-0041",
        "date": "2026-10-15",
        "type": "refactor",
        "area": "cipher-1958-demo",
        "summary": "玩法层改用 **Godot 内建 2D 物理**：删除自研求解器（engine/body.gd + physics.gd + simulation.gd），构件与投射物改为 RigidBody2D（密度→Mass、弹性/摩擦→PhysicsMaterial、120 Hz 与 H5 固定步长一致、重力 980×1.5918=1560），伤害仍在玩法层按「接触冲量÷质量 = 法向接近速度」结算",
        "clauses": [],
        "commits": [
          "59246f0"
        ],
        "evidence": "tools/godot-arena.sh → 静态自检 65 项 + 5 关可通关性全部通过；修复了自研引擎迁移时没有的缺陷（投射物缺 CollisionShape2D 会穿模、弹弓底座挡住小仰角出弹、物理回调里改 freeze 触发 \"flushing queries\"）",
        "pending": false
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
    "unregistered": [],
    "pending": [],
    "errors": [],
    "warnings": []
  },
  "code": {
    "h5": {
      "label": "h5-demo 源码与工具",
      "files": 12,
      "lines": 4724,
      "tests": {
        "files": 7,
        "lines": 1048
      },
      "tools": {
        "files": 12,
        "lines": 4777
      },
      "css": {
        "files": 2,
        "lines": 2043
      }
    },
    "godotDemo": {
      "label": "cipher-1958-demo",
      "scripts": {
        "files": 46,
        "lines": 7606
      },
      "scenes": {
        "files": 15,
        "lines": 1552
      }
    },
    "godotMain": {
      "label": "cipher-1958（主工程）",
      "scripts": {
        "files": 112,
        "lines": 26277
      },
      "scenes": {
        "files": 36,
        "lines": 3864
      }
    },
    "board": {
      "files": 4,
      "lines": 1488
    }
  },
  "checks": {
    "ran": false,
    "retired": true,
    "note": "H5 已于 2026-10-29 停止维护，不再执行其校验或跨端比对"
  },
  "godotChecks": {
    "ran": true,
    "static": {
      "ok": true,
      "count": 165,
      "total": 165,
      "failures": [],
      "errors": 0
    },
    "smoke": {
      "ok": true,
      "count": 119,
      "total": 119,
      "failures": [],
      "errors": 0
    },
    "nav": {
      "ok": true,
      "count": 107,
      "total": 107,
      "failures": [],
      "errors": 0
    },
    "error": null
  },
  "font": null
};
