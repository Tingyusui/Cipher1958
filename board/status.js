/** 人工维护的进度说明。现场校验数据由 board-gen.js 生成。 */
window.BOARD_STATUS = {
  "meta": {
    "title": "密信·1958",
    "subtitle": "A Secret Letter from the Gobi",
    "standard": "README.md · 正式版 UI 与叙事契约",
    "standardNote": "正式 Godot 工程：cipher-1958/；并行任务规范见 DEVELOPMENT_PLAN.md",
    "updatedAt": "2026-12-15",
    "generatedNote": "本页数字分两类：① 人工自评（模块进度、契约状态、风险）来自本文件；② 事实类（git、台账、测试、关卡验证）由 node tools/board-gen.js 现场跑出来。"
  },
  "headline": "校史主线完成第 3、第 6 封后，书桌依次收到戈壁来信与同窗来信。主线回函分卷收纳，两条支线的勋章挂在公文包后盖。",
  "legend": [
    {
      "key": "done",
      "label": "已达标",
      "note": "契约条款已满足，或已有可复现证据"
    },
    {
      "key": "partial",
      "label": "部分达标",
      "note": "方向对但有明确缺口，缺口写在说明里"
    },
    {
      "key": "todo",
      "label": "未达标",
      "note": "尚未实现，或与契约直接冲突"
    },
    {
      "key": "unchecked",
      "label": "待核查",
      "note": "还没人逐条核对过，不代表没问题"
    }
  ],
  "streams": [
    {
      "id": "framework",
      "name": "Godot 书桌与书信框架",
      "weight": 45,
      "progress": 80,
      "status": "正式版基线可运行",
      "facts": [
        "三条线独立取信。主线档案每卷四份，支线勋章可取下看旁白、放回或重玩",
        "正式版继承 Demo 的书桌美术、拆信、结算、档案与完整设置页，两个工程均可独立导入",
        "存档按稳定 ID 关联，原子写入，支持备份与原型旧档回退"
      ],
      "evidence": [
        "review/2026-10-29-archive-reply/REVIEW.md",
        "npm run godot:verify；npm run board 现场采集结果见事实区"
      ],
      "next": [
        "复核目标平台窗口比例、鼠标和触屏交互"
      ]
    },
    {
      "id": "missions",
      "name": "任务目录与正式内容",
      "weight": 30,
      "progress": 20,
      "status": "三组任务已接入正式版",
      "facts": [
        "Rongjin 校史主线从《一车红砖》开始。完成《屋顶电台》可收 QP0901 的戈壁来信，完成《护芯》可收 Flyto 的同窗来信",
        "玩法脚本、资源、密信和回函随包维护；发行顺序单独编排",
        "任务包校验包含标识、叙事字段、草稿、静态资源边界；Godot 可逐包启动检查",
        "QP0901 四关按 Rongjin 的纸质水粉风格更新。已有验收覆盖三项投掷任务的通关路径、抢图纸与口粮的弹丸反弹、口粮的落箱与粮袋坠地，以及点火的过场、暂停、重开与结算"
      ],
      "evidence": [
        "npm run catalog:check",
        "npm run mission:check"
      ],
      "next": [
        "收集三组内容在目标平台的完整试玩反馈"
      ]
    },
    {
      "id": "delivery",
      "name": "工程验证与交付",
      "weight": 25,
      "progress": 45,
      "status": "1.0.0 桌面发行包已构建，跨平台真机验收待补齐",
      "facts": [
        "正式 PCK 包含来信顺序和任务包，排除弹弓演示场景与自检资源",
        "macOS 通用包、Windows x86_64 包和 Linux 双架构包已解压校验，逐包检查书桌及发行关卡首帧",
        "Apple Silicon 实机从解压后的应用进入书桌并正常退出，包内资源已验证两封邀请和七枚勋章取放",
        "CI 检查工具、任务包目录、台账；本机完整运行 Godot 静态、界面、导航与演示回归"
      ],
      "evidence": [
        "npm run verify",
        "npm run godot:release",
        "npm run board"
      ],
      "next": [
        "验证 Windows、Linux 和 Intel Mac 原生启动及中文显示",
        "按目标机器验收输入、画面和性能"
      ]
    }
  ],
  "migration": {
    "title": "正式框架迁移",
    "source": "README E-16/E-17、L-1/L-2、S-1；DEVELOPMENT_PLAN.md",
    "items": [
      {
        "action": "正式任务包与发行顺序分离",
        "clauses": "E-16,E-17,B-1",
        "status": "done",
        "where": "missions/ / Game / Save"
      },
      {
        "action": "独立任务可预览、重开、结算并归档",
        "clauses": "L-1,L-2,B-4,B-6",
        "status": "done",
        "where": "Game / tools/godot-mission.sh"
      },
      {
        "action": "恢复完整设置并保留存档安全写入",
        "clauses": "E-17,S-1",
        "status": "done",
        "where": "Save / settings.tscn"
      },
      {
        "action": "各作者制作正式任务及来信与回函",
        "clauses": "E-11,B-2",
        "status": "todo",
        "where": "missions/<作者>/<任务>/"
      }
    ]
  },
  "contract": {
    "note": "只验收活跃 Godot 实现。H5 与历史骨架冻结，不再影响契约判断；以下条目基于现有实现与证据，未核查部分不宣称完成。",
    "groups": [
      {
        "id": "M",
        "title": "第 2 章 · 主界面",
        "clauses": [
          {
            "id": "M-1",
            "status": "unchecked",
            "note": "已对照黑风口与 QP0901 三个新任务的旧纸界面和构件纹理，其余正式任务待逐包检查。"
          },
          {
            "id": "M-2",
            "status": "done",
            "note": "书桌原有构图保留，邀请信收好后小信封落在钢笔右侧。可用 screen_shot.tscn -- --routes 复核。"
          },
          {
            "id": "M-3",
            "status": "done",
            "note": "主界面无关卡列表 / 章节网格"
          },
          {
            "id": "M-4",
            "status": "done",
            "note": "书桌仅保留标题、道具、标签、齿轮与交互反馈"
          },
          {
            "id": "M-5",
            "status": "done",
            "note": "已送达的信封留在原处，单线送完不影响其他信封，全部送达时点击有提示"
          },
          {
            "id": "M-6",
            "status": "done",
            "note": "无任何归档时公文包仍可打开，内页是一张空白档案页 +「档案尚未归档」"
          },
          {
            "id": "M-7",
            "status": "done",
            "note": "Godot 标题为定稿摄影稿，其他标题由主题注入书法体"
          },
          {
            "id": "M-8",
            "status": "unchecked",
            "note": "仅验收 Godot；原跨端说明已失效，需按当前契约单独核查。"
          },
          {
            "id": "M-9",
            "status": "unchecked",
            "note": "仅验收 Godot；原跨端说明已失效，需按当前契约单独核查。"
          },
          {
            "id": "M-10",
            "status": "done",
            "note": "主线完成三封和六封后分别收到邀请。导航回归覆盖收好、重返书桌与三线取信。"
          }
        ]
      },
      {
        "id": "E",
        "title": "第 3 章 · 信封界面",
        "clauses": [
          {
            "id": "E-1",
            "status": "done",
            "note": "信封只读队首，无关卡列表、翻页、锁定占位与页码"
          },
          {
            "id": "E-2",
            "status": "done",
            "note": "从所选信封取该线首个未完成的任务，档案重玩不改变来信。"
          },
          {
            "id": "E-3",
            "status": "unchecked",
            "note": "仅验收 Godot；原跨端说明已失效，需按当前契约单独核查。"
          },
          {
            "id": "E-6",
            "status": "unchecked",
            "note": "仅验收 Godot；原跨端说明已失效，需按当前契约单独核查。"
          },
          {
            "id": "E-7",
            "status": "unchecked",
            "note": "仅验收 Godot；原跨端说明已失效，需按当前契约单独核查。"
          },
          {
            "id": "E-8",
            "status": "unchecked",
            "note": "仅验收 Godot；原跨端说明已失效，需按当前契约单独核查。"
          },
          {
            "id": "E-9",
            "status": "unchecked",
            "note": "仅验收 Godot；原跨端说明已失效，需按当前契约单独核查。"
          },
          {
            "id": "E-10",
            "status": "unchecked",
            "note": "仅验收 Godot；原跨端说明已失效，需按当前契约单独核查。"
          },
          {
            "id": "E-11",
            "status": "done",
            "note": "任务包校验检查背景和任务，并按任务契约检查行动建议。正式版黑风口来信展示背景和任务。"
          },
          {
            "id": "E-12",
            "status": "partial",
            "note": "框架显示包装后的文本，正式任务文字待审核。"
          },
          {
            "id": "E-13",
            "status": "unchecked",
            "note": "仅验收 Godot；原跨端说明已失效，需按当前契约单独核查。"
          },
          {
            "id": "E-14",
            "status": "unchecked",
            "note": "仅验收 Godot；原跨端说明已失效，需按当前契约单独核查。"
          },
          {
            "id": "E-15",
            "status": "done",
            "note": "密信页只回退到主界面，不回退到关卡选择"
          },
          {
            "id": "E-16",
            "status": "done",
            "note": "各线按本线发行顺序独立推进，主线结束后仍能接收支线。"
          },
          {
            "id": "E-17",
            "status": "done",
            "note": "完成记录按稳定 ID 读取。旧存档补发邀请信，已收好的信不会重复投递。"
          },
          {
            "id": "E-18",
            "status": "done",
            "note": "开始行动切换到独立场景，旧界面随场景卸载。"
          }
        ]
      },
      {
        "id": "B",
        "title": "第 4 章 · 公文包与其余界面",
        "clauses": [
          {
            "id": "B-1",
            "status": "done",
            "note": "主线一封一夹，按索引签分卷；支线只挂勋章"
          },
          {
            "id": "B-2",
            "status": "done",
            "note": "主线每个档案夹内保留单页完成回函。"
          },
          {
            "id": "B-3",
            "status": "done",
            "note": "未完成或已移出目录的任务不占位"
          },
          {
            "id": "B-4",
            "status": "done",
            "note": "完成记录必需；星级/分数仅用于 scored 任务"
          },
          {
            "id": "B-5",
            "status": "done",
            "note": "夹页悬停仅暖光高亮不抬起，点击抽出打开单页回函，合上推回"
          },
          {
            "id": "B-6",
            "status": "done",
            "note": "无下一页/页码；长文内页滚动，只有 replayable 任务展示回忆，按其独立场景进入"
          },
          {
            "id": "B-7",
            "status": "done",
            "note": "包底投影与前景遮挡；纸叠间距随数量计算，回归覆盖 1/3/5/8/12 份"
          },
          {
            "id": "B-8",
            "status": "done",
            "note": "牛皮档案内页、索引签与装订沿；标题和三段回复同时渐显，不用撕裂信纸、不闪白"
          },
          {
            "id": "B-9",
            "status": "done",
            "note": "返回按钮实际可见可点；Esc 按层级合上或返回"
          },
          {
            "id": "B-10",
            "status": "done",
            "note": "两排勋章与后盖内衬共用透视，避开铜扣。导航回归逐枚点击、查阅旁白、按 Esc 放回，并实测勋章重玩。"
          }
        ]
      },
      {
        "id": "G",
        "title": "第 1 章 · 全局约束",
        "clauses": [
          {
            "id": "G-1",
            "status": "partial",
            "note": "沿用原界面与演示叙事，正式文案及资源待复核。"
          },
          {
            "id": "G-3",
            "status": "done",
            "note": "米黄 / 棕 / 墨色暖色系，与 UI_DESIGN_BOARD.md 色彩规范一致"
          },
          {
            "id": "G-4",
            "status": "done",
            "note": "书法体和系统正文缺字时使用随包楷体。运行 python3 cipher-1958/assets/fonts/desk_kai.py 检查新增文案的字形覆盖。"
          },
          {
            "id": "G-5",
            "status": "unchecked",
            "note": "仅验收 Godot；原跨端说明已失效，需按当前契约单独核查。"
          },
          {
            "id": "G-6",
            "status": "done",
            "note": "各线从对应信封领取新任务，公文包内提供回函和勋章回忆"
          },
          {
            "id": "G-7",
            "status": "unchecked",
            "note": "仅验收 Godot；原跨端说明已失效，需按当前契约单独核查。"
          }
        ]
      },
      {
        "id": "W",
        "title": "第 4 章 · Demo 黑风口风力关卡",
        "clauses": [
          {
            "id": "W-1",
            "status": "done",
            "note": "任务 6 使用独立 sandstorm.tscn；原有关卡场景与前五项数据未改，逐发风序列完全来自任务数据"
          },
          {
            "id": "W-2",
            "status": "done",
            "note": "二维风只作用于腾空弹丸，预测按同一 FIXED_DT 计入 ax/ay；55°/100%→58°/100% 常速为 2370 分、2 发、3 星"
          },
          {
            "id": "W-3",
            "status": "done",
            "note": "非零风均有随强度增密的沙粒；沙尘发全部瞄准辅助关闭，边缘黄沙向弹弓渐浅且弹弓周围清晰，实渲染截图确认不遮 HUD"
          }
        ]
      },
      {
        "id": "T",
        "title": "第 5 章 · 文案与叙事规范",
        "clauses": [
          {
            "id": "T-1",
            "status": "unchecked",
            "note": "旧 H5 文本守卫不再作为证据；Godot 当前回函与任务文案待正式内容确定后全面复核"
          },
          {
            "id": "T-2",
            "status": "partial",
            "note": "提供策略提示的任务至少写两条建议，可执行性由作者验收。"
          }
        ]
      }
    ]
  },
  "phases": [
    {
      "id": "framework",
      "title": "阶段一 · 正式版框架",
      "items": [
        {
          "name": "独立任务包、路由和发行顺序",
          "status": "done",
          "note": "三份独立目录，支持单包预览"
        },
        {
          "name": "存档安全写入、备份与完整设置",
          "status": "done",
          "note": "保留版本 1 与已有任务 ID"
        }
      ]
    },
    {
      "id": "content",
      "title": "阶段二 · 团队并行制作",
      "items": [
        {
          "name": "Rongjin、QP0901 和 Flyto 制作任务",
          "status": "done",
          "note": "三组均已有任务接入正式版，目标平台的完整试玩待验收"
        },
        {
          "name": "Demo 黑风口独立风力玩法",
          "status": "done",
          "note": "已完成两发参考路径验证"
        },
        {
          "name": "集成并排列来信顺序",
          "status": "done",
          "note": "正式投递顺序已登记在 missions/release_order.json"
        }
      ]
    },
    {
      "id": "delivery",
      "title": "阶段三 · 发行验收",
      "items": [
        {
          "name": "生成框架资源包",
          "status": "done",
          "note": "npm run godot:pack"
        },
        {
          "name": "三平台导出与解压回测",
          "status": "done",
          "note": "npm run godot:release 验证包内任务首帧、架构和 SHA-256"
        },
        {
          "name": "各平台真机验收",
          "status": "todo",
          "note": "Apple Silicon 已验证启动和退出。各平台仍需实测输入、窗口比例、存档与性能。"
        }
      ]
    }
  ],
  "risks": [
    {
      "level": "mid",
      "text": "macOS 仅做本地临时签名，Windows 未签名。书法字体和《第一课》录音已附署名，仓库中尚未找到单独的分发授权记录。"
    },
    {
      "level": "mid",
      "text": "新增支线任务时需补齐勋章图案、旁白，并复核包盖挂放位置。"
    },
    {
      "level": "mid",
      "text": "CI 尚无 Godot 运行时，合并前需要运行完整 Godot 回归。"
    }
  ],
  "next": [
    {
      "text": "在目标平台逐项体验三线的完整玩法与回忆",
      "why": "自动化已覆盖投递、回顾与任务入口，完整玩法仍需目标平台试玩"
    },
    {
      "text": "在目标机器解压发行包并验收交互",
      "why": "确认实际输入、显示比例和运行性能"
    }
  ]
};
