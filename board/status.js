/** 当前维护范围：Godot；H5 冻结。事实数字由 board-gen.js 现场生成。 */
window.BOARD_STATUS = {
  "meta": {
    "title": "密信·1958",
    "subtitle": "A Secret Letter from the Gobi",
    "standard": "README.md · UI 与叙事执行标准 v0.2",
    "standardNote": "唯一维护：cipher-1958-demo/；H5 与历史 Godot 骨架冻结",
    "updatedAt": "2026-10-29",
    "generatedNote": "本页数字分两类：① 人工自评（模块进度、契约状态、风险）来自本文件；② 事实类（git、台账、测试、关卡验证）由 node tools/board-gen.js 现场跑出来。"
  },
  "headline": "2026-10-29 起停止维护 H5。档案改为牛皮档案内页上的单页完成回函：来信收悉 / 办理回报 / 归档附记，与密信形成往返；无下一页、页码或旧剧情拼接。现有五个弹弓任务仅为演示，任务目录按稳定 ID 关联存档，每项可指定独立玩法场景。",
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
      "status": "进行中",
      "facts": [
        "唯一活跃工程 cipher-1958-demo/；H5 已冻结，默认校验和看板不再执行跨端比对",
        "书桌 → 当前密信 → 独立任务场景 → 完成归档 → 单页回函，Esc 分层返回",
        "牛皮档案夹内页承载回函，与密信三段阅读结构对齐，合上下方正中可回忆任务，长文内页滚动",
        "移除旧 story + epilogue 拼接、下一页、页码和撕裂信纸背景；独立 reply 三段表达任务已办妥"
      ],
      "evidence": [
        "review/2026-10-29-archive-reply/REVIEW.md",
        "npm run godot:verify；npm run board 现场采集结果见事实区"
      ],
      "next": [
        "继续复核窗口比例与触屏输入",
        "完成设置语言/画质实际应用及存档加固"
      ]
    },
    {
      "id": "missions",
      "name": "任务目录与正式内容",
      "weight": 30,
      "progress": 20,
      "status": "框架可用，正式内容待制作",
      "facts": [
        "有序任务目录 data/mission_catalog.json：稳定标识、独立场景、可重玩/可评分开关、独立完成回函",
        "队首与档案按目录顺序查询，增减/重排不重编号、不把旧进度错配给其他任务",
        "当前五个弹弓演示仅用于框架回归；正式任务数和玩法未定",
        "不同玩法不要求具备弹弓构件、投掷次数或星级；仅完成标记也可归档"
      ],
      "evidence": [
        "npm run catalog:check",
        "目录回归：空目录、非连续标识、删除/重排、无评分、不可重玩、独立场景；Node 工具回归包含 12 项目录"
      ],
      "next": [
        "团队逐项制作正式任务、对应来信与完成回函",
        "增加或替换任务时用新的稳定 ID，保留旧档关联规则"
      ]
    },
    {
      "id": "delivery",
      "name": "工程验证与交付",
      "weight": 25,
      "progress": 45,
      "status": "进行中",
      "facts": [
        "校验入口只执行工具/目录/台账/Godot；CI 尚未配置 Godot，明确只检查工具、目录与台账",
        "自检、截图、导航与自动打靶采用内存存档，不覆盖玩家进度",
        "数据/界面/导航现场运行，成功标记不能掩盖 stderr 引擎错误"
      ],
      "evidence": [
        "npm run test:tools",
        "npm run verify",
        "npm run track:check"
      ],
      "next": [
        "存档字段类型校验、原子写入与回退",
        "配置目标平台导出与 Godot CI runtime",
        "完成目标平台手测；发布前 track:strict"
      ]
    }
  ],
  "migration": {
    "title": "档案与任务框架迁移",
    "source": "README B-2/B-4/B-6/B-8；2026-10-29 用户决定",
    "items": [
      {
        "action": "停止 H5 维护与默认跨端比对",
        "clauses": "G-6",
        "status": "done",
        "where": "AGENTS.md / README / DEVELOPMENT_PLAN / package scripts / CI / 看板"
      },
      {
        "action": "档案单页完成回函，移除旧剧情、下一页与页码",
        "clauses": "B-2,B-6",
        "status": "done",
        "where": "archive_screen.gd / archive.tscn / mission_catalog.json"
      },
      {
        "action": "牛皮档案内页替代撕裂信纸，三段回复与密信阅读结构对齐",
        "clauses": "B-8",
        "status": "done",
        "where": "archive.tscn；复用 archive_folder_v2 材质，页内滚动"
      },
      {
        "action": "稳定 ID 与独立任务场景；评分与重玩可选",
        "clauses": "B-1,B-4,B-6,E-2,E-17",
        "status": "done",
        "where": "任务目录 / C1958Levels / Game.start_level / Save"
      },
      {
        "action": "团队制作正式任务及对应来信/回函",
        "clauses": "E-11,B-2",
        "status": "todo",
        "where": "当前五个弹弓演示不计为正式内容完成"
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
            "note": "仅验收 Godot；原跨端说明已失效，需按当前契约单独核查。"
          },
          {
            "id": "M-2",
            "status": "unchecked",
            "note": "仅验收 Godot；原跨端说明已失效，需按当前契约单独核查。"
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
            "note": "全部送达后信封封口敞开、无印章，点击提示「密信已全部送达」，不报错"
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
            "note": "只展示存档队首那一封（Save.queueHead：尚未通关的下一封），不再自己记关卡号"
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
            "note": "三段式齐全：历史背景 / 任务 / 行动建议，且由 Levels.validate() 强制"
          },
          {
            "id": "E-12",
            "status": "done",
            "note": "三段措辞已按 5.2 包装，并有界面文本守卫测试"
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
            "note": "通关结算改为「回到书桌」；回主界面时桌上信封自动换成下一封（浏览器实测）"
          },
          {
            "id": "E-17",
            "status": "done",
            "note": "进度落在 localStorage 存档（版本化、损坏回退），队首由完成记录推导并有单元测试"
          },
          {
            "id": "E-18",
            "status": "done",
            "note": "「开始行动」前撤下信纸、信封与过渡层，信封界面回到 sealed 态；关卡剧情改在档案重读（浏览器实测）"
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
            "note": "按任务目录列出已完成项，数量和稳定 ID 不写死"
          },
          {
            "id": "B-2",
            "status": "done",
            "note": "独立 reply 以完成口吻回应对应来信，不展示旧 story/epilogue"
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
          }
        ]
      },
      {
        "id": "G",
        "title": "第 1 章 · 全局约束",
        "clauses": [
          {
            "id": "G-1",
            "status": "done",
            "note": "1958 年与两弹一星贯穿文案；BGM 用中科大校歌《永恒的东风》"
          },
          {
            "id": "G-3",
            "status": "done",
            "note": "米黄 / 棕 / 墨色暖色系，与 UI_DESIGN_BOARD.md 色彩规范一致"
          },
          {
            "id": "G-4",
            "status": "done",
            "note": "Godot 字体子集已入库，主题变体与正文回落已接入；新增标题仍须做实际字形检查"
          },
          {
            "id": "G-5",
            "status": "unchecked",
            "note": "仅验收 Godot；原跨端说明已失效，需按当前契约单独核查。"
          },
          {
            "id": "G-6",
            "status": "done",
            "note": "信封 = 开始游戏逻辑的唯一入口（不再选关）；公文包 = 已归档叙事的唯一回顾入口"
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
        "title": "第 4 章 · 黑风口风力关卡",
        "clauses": [
          {
            "id": "W-1",
            "status": "done",
            "note": "任务 6 使用独立 sandstorm.tscn；原有关卡场景与前五项数据未改，逐发风序列完全来自任务数据"
          },
          {
            "id": "W-2",
            "status": "done",
            "note": "风只作用于腾空弹丸，预测按同一 FIXED_DT 计入 ax；55°/100%→60°/100% 两次常速均为 2370 分、2 发、3 星"
          },
          {
            "id": "W-3",
            "status": "done",
            "note": "当前发/下一发有风向袋与等级预告；沙尘发 8 点预览、无落点，实渲染截图确认不遮 HUD"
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
            "status": "done",
            "note": "行动建议均为可执行条目（角度 / 力度 / 瞄准点 / 连锁顺序），由 Levels.validate() 与单元测试强制"
          }
        ]
      }
    ]
  },
  "phases": [
    {
      "id": "framework",
      "title": "阶段一 · 框架与档案",
      "items": [
        {
          "name": "书桌、密信、返回与状态切换",
          "status": "doing",
          "note": "鼠标/键盘回归已补，窗口比例与触屏继续验收"
        },
        {
          "name": "单页完成回函与档案内页",
          "status": "done",
          "note": "无下一页/页码，独立回复与来信对齐"
        },
        {
          "name": "独立任务目录与场景路由",
          "status": "done",
          "note": "稳定 ID、可选评分/重玩、增减与重排"
        }
      ]
    },
    {
      "id": "content",
      "title": "阶段二 · 正式任务制作",
      "items": [
        {
          "name": "正式关卡与不同玩法",
          "status": "doing",
          "note": "黑风口已完成独立风力玩法与两发参考路径；正式任务总量仍由用户后续决定"
        },
        {
          "name": "逐项编写密信与完成回函",
          "status": "todo",
          "note": "已有框架演示回复，正式叙事待对应新任务写作"
        }
      ]
    },
    {
      "id": "delivery",
      "title": "阶段三 · 加固与交付",
      "items": [
        {
          "name": "存档安全写入与损坏回退",
          "status": "todo",
          "note": "自检隔离已做，正式存档加固未完成"
        },
        {
          "name": "语言、画质设置实际应用",
          "status": "todo",
          "note": "当前只保存选项，不能算生效"
        },
        {
          "name": "目标平台导出与真机验收",
          "status": "todo",
          "note": "触屏、窗口、性能与平台兼容仍需手测"
        }
      ]
    }
  ],
  "risks": [
    {
      "level": "high",
      "text": "正式任务仍未形成完整内容计划。原五个弹弓样例与黑风口只验证框架及扩展玩法，不代表最终关卡数量。"
    },
    {
      "level": "high",
      "text": "正式存档仍缺字段校验、原子写入与备份；语言与画质设置仍只存值未应用。"
    },
    {
      "level": "mid",
      "text": "纸叠间距回归覆盖到 12 份，更多任务需要进一步验证标题辨识与访问方式；长文只在内页滚动。"
    },
    {
      "level": "mid",
      "text": "H5 为冻结历史原型，旧工具和说明只供查阅，不作为持续维护或交付要求。"
    },
    {
      "level": "mid",
      "text": "CI 尚无 Godot 运行时；工具绿灯不能替代 Godot 全套、本机与目标平台验收。"
    }
  ],
  "next": [
    {
      "text": "制作正式任务及对应密信/回函",
      "why": "按稳定 ID 新增或替换，不复用已改变含义的 ID"
    },
    {
      "text": "加固存档并应用语言/画质设置",
      "why": "框架仍有明确未完成行为"
    },
    {
      "text": "验证窗口比例、触屏与目标平台导出",
      "why": "桌面截图和无渲染回归覆盖不到全部交互"
    }
  ]
};
