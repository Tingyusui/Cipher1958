# cipher-1958-demo ｜《密信·1958》Godot 可玩原型

> 这是**可运行原型**（Godot 4.7.2 + GDScript），用来先行验证玩法与 UI 契约；
> 视觉与叙事的**执行标准是仓库根目录的 [`README.md`](../README.md)**（v0.2），本合同样受其约束。
> 2026-10-27 起，本目录作为正式交付的演进基础；历史骨架暂停独立开发，见 [交付计划](../DEVELOPMENT_PLAN.md)。

---

## 一、怎么跑

```bash
# 用编辑器打开（推荐，能直接看布局与自动演示）
/Applications/Godot_mono.app/Contents/MacOS/Godot --path cipher-1958-demo

# 直接跑主场景
/Applications/Godot_mono.app/Contents/MacOS/Godot --path cipher-1958-demo res://scenes/menu/main_menu.tscn
```

| 操作 | 说明 |
|------|------|
| 桌上**信封** | 唯一的开局入口：浮起到 P2 信封特写 → 拆封 → P3 密信三段式 →「开始行动」直接进关 |
| 桌上**公文包** | 档案：只收已归档的密信，点开可重读剧情（没有归档时是一张空白档案页） |
| 右上**齿轮** | 打开设置（音量 / 画质 / 语言 / 清空进度） |
| **拖拽皮兜** | 在弹弓附近按住往反方向拉，右下角显示力度与角度，松手发射；虚线是预测弹道 |
| `Esc` / `P` | 暂停（信纸样式的子菜单：继续 / 重新开始 / 回到书桌） |
| `R` | 重新开始本封密信 |

### 字体（G-4，开箱可用）

Godot 端首选 `assets/fonts/郭沫若书法字体-subset.ttf`（1.20 MB，**进版本库**）。
它是 H5 与 Godot 两端「会渲染」用字的并集子集，含原字体缺的 16 个拼合补字；
新机器 clone 下来直接运行即可，**不再需要手动拷字体**。

完整版 `郭沫若书法字体-comp.ttf` / `-fixed.ttf` / 原始 `.ttf` 体积大，仍然不进库；
本地放了就会作为后置兜底。子集更新流程：

```bash
cd h5-demo
npm run font:all                 # 修元数据 → 补字 → 抽两端子集 → 清单 → 审计
cp assets/fonts/郭沫若书法字体-subset.ttf ../cipher-1958-demo/assets/fonts/
```

两端子集必须逐字节相同（Git 对相同内容只存一份 blob）。没有子集时程序**不会崩**：
`scripts/core/fonts.gd` 会回落到系统仿宋 / 楷体，静态自检会明确报「G-4 未达标」。

---

## 二、代码怎么分层

```
scenes/
  menu/    main_menu（书桌）· envelope（信封三态）· archive（档案）· settings
  game/    level（关卡）· block（构件）
  debug/   test_runner（静态自检）· screen_smoke（界面冒烟）· auto_play（自动打靶）
scripts/
  core/    game（路由与队首）· save（存档）· sfx（程序化音效）· fonts（字体）· theme_setup
  data/    materials（六种材质）· levels（五封密信：叙事 + 构件布局）
  art/     theme_palette（五套配色）· desk（书桌）· backdrop（关卡背景）· material_art（构件画法）
  game/    constants（玩法常量）· level（弹弓玩法全部规则）· block · projectile · blocks · particles · aim_guide
  ui/      prop（道具基类）· envelope_prop · briefcase_prop · level_hud · *_screen
  debug/   auto_play · test_runner · screen_smoke
ui/        theme.tres（颜色与样式盒，字体由 theme_setup 运行时注入）
```

### 物理：用 Godot 内建 2D 物理（与 H5 的差异已登记）

H5 原型自带一套顺序冲量求解器；**本端不再自研物理**，构件与投射物都是 `RigidBody2D`：

| 项 | 做法 |
|----|------|
| 重力 | `project.godot` 的 980 × `gravity_scale`(1560/980) = **1560 px/s²**，与 H5 同值 |
| 步长 | `physics_ticks_per_second=120`，与 H5 的固定步长一致 |
| 质量 | 材质表的 `density` × 形状面积，直接写进 `mass` |
| 弹性 / 摩擦 | 材质表的 `restitution` / `friction` 直接写进 `PhysicsMaterial` |
| 伤害 | `max(0, 接近速度 - threshold) × damageScale × min(2.5, 撞击方质量/自身质量)`；接近速度取「接触冲量 ÷ 自身质量」（`PhysicsDirectBodyState2D.get_contact_impulse`） |
| 投射物 | `ccd_mode = CAST_RAY` 连续碰撞检测，避免高速穿模 |

**代价**：求解器细节（迭代、位置修正、休眠、接触点）由引擎决定，**手感一致但落点不会与 H5 逐像素相同**。
数据与叙事仍逐值同源，由 `npm run godot:parity` 守住（357 项）。

### 美术留位（后期换位图不用改绘制代码）

每一处绘制都留了「填路径即替换」的开关：

| 想替换 | 改哪里 |
|--------|--------|
| 六种构件贴图（玻璃 / 木板 / 石头 / 钢材 / 靶标 / 校徽） | `scripts/data/materials.gd` 里对应材质的 `texture` 字段，文件放 `assets/blocks/` |
| 关卡背景（五套主题） | `scripts/art/theme_palette.gd` 里对应主题的 `bitmap` 字段，文件放 `assets/backgrounds/` |
| 首页书桌 | `assets/art/menu_desk_final.png`（`MainMenu/World/Backdrop` 的 `texture`，定稿摄影稿） |
| 首页齿轮悬停叠层 | `assets/art/menu_gear_overlay.png`（`MainMenu/World/Gear/Overlay` 的 `texture`；换定稿图后需按同一中心重裁，否则静止态会出现重影） |
| 铺纸 / 信封界面书桌 | 信封界面场景里 `Desk` 节点的 `desk_texture` / `paper_texture` |
| 弹弓木架 | `AimGuide` 节点的 `set_texture()` |
| 字体 | `scripts/core/fonts.gd` 的候选表 |

---

## 三、自检怎么跑

```bash
npm run godot:check:demo   # 静态检查：逐脚本解析 + 带 autoload 的完整上下文加载
npm run godot:parity       # 与 H5 逐值比对：材质 / 关卡布局 / 叙事文本 / 玩法常量
npm run godot:arena        # 无渲染自检：静态 64 项 + 界面冒烟 45 项 + 5 关可通关性
npm run godot:verify       # 上面三条串起来跑（建议改完必跑）
```

`godot:arena` 可以裁剪：

```bash
tools/godot-arena.sh --static                 # 只跑静态自检 + 界面冒烟（约 25 秒）
tools/godot-arena.sh --level 3                # 只跑第 3 封密信的可通关性
tools/godot-arena.sh --level 3 --shots "27:1.0;25:1.0" --tries 3
```

> 注意：Godot 无渲染运行**不会快进物理**，一局仍按 120 Hz 的真实时间推进，
> 所以 5 关可通关性要并行跑约 1.5 分钟。

在编辑器里看自动演示：给 `scenes/game/level.tscn` 挂一个 `AutoPlay` 节点
（脚本 `scripts/debug/auto_play.gd`），它调用的是与玩家手打完全相同的公开接口。

---

## 四、参考路径与调参

`selfcheck/arena.json` 存着五封密信的**可通关参考路径**（角度 / 力度），
`godot:arena` 用它做回归。改了材质、构件布局或物理参数后：

1. 先 `tools/godot-arena.sh --level N --shots "角度:力度"` 试；
2. 通了就把新路径写回 `selfcheck/arena.json`；
3. 顺手跑 `npm run godot:parity` 确认数据没有与 H5 漂移。

---

## 五、已知限制

- **难度偏松**：内建物理对薄柱更宽容，目前 5 关都能按行动建议一发达成（已在根 README §9.1 登记）；调参前先真机手测手感。
- **音乐**：原型只有程序化音效（`scripts/core/sfx.gd`），背景音乐尚未接入；H5 的校歌旋律在 `h5-demo/js/core/audio.js`，可移植。
- **输入层未做自动化**：触屏拖拽手感与帧率只能真机手测，无渲染自检覆盖不到。
- 界面文案目前只有中文（H5 有中英双语）；语言选项已留在设置里。
