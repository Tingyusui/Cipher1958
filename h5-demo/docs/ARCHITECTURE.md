# 架构说明 · 《密信·1958》H5

本文说明代码分层、关键数据流与扩展方式，面向接手开发的同学。

---

## 一、分层总览

```
                    ┌─────────────────────────────────────────┐
   浏览器层          │ index.html + css/*.css                  │
                    │ 场景：书桌 / 信件 / 档案 / 设置 / 关卡内  │
                    │ 信封界面三态：拾起 / 旁白（信封旁）/ 密信 │
                    └───────────────┬─────────────────────────┘
                                    │ data-action 事件委托
                    ┌───────────────▼─────────────────────────┐
   UI 层             │ js/ui/app.js                            │
                    │ SceneManager / Desk(视差) / MainScreen /│
                    │ EnvelopeScreen(三态) / ArchiveScreen /  │
                    │ Settings / StoryOverlay / ResultOverlay │
                    └───────┬───────────────────────┬─────────┘
                            │                       │
              ┌─────────────▼──────────┐   ┌────────▼───────────────┐
   控制层      │ js/engine/controller.js│   │ js/core/audio.js       │
              │ 指针·触摸·键盘 + 主循环 │   │ WebAudio 合成音效/BGM  │
              └───┬──────────┬─────────┘   └────────────────────────┘
                  │          │
       ┌──────────▼───┐  ┌───▼──────────────┐  ┌────────────────────┐
   表现层│ renderer.js │  │ particles.js      │  │ core/i18n.js       │
       │ Canvas 绘制  │  │ 碎屑/尘土/飘分     │  │ 中英双语           │
       └──────────────┘  └──────────────────┘  └────────────────────┘
                  │
       ┌──────────▼───────────────────────────────────────────────┐
   规则层│ js/engine/simulation.js                                  │
       │ 蓄力 / 发射 / 伤害 / 得分 / 胜负（完全不依赖 DOM）         │
       └──────────┬──────────────────────────┬────────────────────┘
                  │                          │
       ┌──────────▼─────────┐    ┌───────────▼──────────────┐
   数据层│ engine/physics.js │    │ data/materials.js         │
       │ 刚体 + 碰撞求解     │    │ data/levels.js（关卡+叙事）│
       └────────────────────┘    └──────────────────────────┘
                  │
       ┌──────────▼─────────┐
   基础层│ core/util.js       │  数学 / 确定性随机 / 事件总线
       └────────────────────┘
```

**关键约束**：`core/util|i18n|save`、`data/*`、`engine/physics|simulation` 这七个文件**不引用任何浏览器 API**。
因此它们可以被 `tools/lib/load-game.js` 用 Node 的 `vm` 模块按顺序加载，用于单元测试、关卡搜索与回归验证。
凡是会碰 `document` / `window` / `canvas` 的代码，一律放在 `renderer / particles / controller / ui / audio` 中。

---

## 二、数据流：一次发射发生了什么

```
玩家按下并拖动
  └─ controller.pointerdown/pointermove
       └─ simulation.aimAt(x, y)           拉伸被限制在 MAX_DRAG=132px 内
            └─ renderer.drawTrajectory(simulation.predictTrajectory(30))
                 · 用重力 + 初速度做无碰撞积分，遇到刚体即停止并画十字命中提示

玩家松手
  └─ controller.pointerup → simulation.launch()
       ├─ 新建 projectile 刚体（质量由 materials.density × 面积 得到）
       ├─ shotsLeft--，phase = 'flying'
       └─ events.emit('launch')  → controller → Audio.play('launch') + 尘土粒子

每个固定步长（1/120 s）
  └─ physics.World.step(dt)
       ├─ 积分速度 → 积分位置
       ├─ 宽相（按 minX 排序扫描）→ 窄相（圆-圆 / 圆-矩形 / 矩形-矩形）
       ├─ 8 次顺序冲量迭代：法向冲量 + 库仑摩擦
       ├─ 位置修正（Baumgarte × 0.7，保留 0.35px slop）
       ├─ 静息阻尼（接触且低速时额外衰减，避免堆叠抖动）
       └─ 产出 impacts[]（法向相对速度、接触点）
  └─ simulation.processImpacts()
       └─ Materials.damageOf(攻击方质量, 受击方质量, 材质, 撞击速度)
            └─ hp <= 0 → destroyBody() → score += material.score
                 └─ events.emit('destroy') → 粒子碎屑 + 破碎音效 + 飘分 + 屏幕震动
  └─ simulation.checkSettled()  —— 世界静止 0.5s（或无投射物）即结算本发
       ├─ 目标清空 → win()：剩余发射 × 250 分奖励 → stars() → events.emit('win')
       ├─ 机会耗尽 → lose()
       └─ 否则 phase = 'ready'，回到瞄准
```

UI 只需监听 `controller.events`（`score` / `shot-end` / `win` / `lose`），
不需要知道物理细节；`ui/app.js` 在收到 `win`/`lose` 后写存档并弹出结算面板。

---

## 三、物理引擎要点

文件：`js/engine/physics.js`

| 项目 | 实现 |
|------|------|
| 形状 | 圆（`r`）与轴对齐矩形（`w/h`），**无旋转** |
| 质量 | `mass` 由上层按 `材质密度 × 面积` 计算；`invMass = 0` 表示静态 |
| 积分 | 半隐式欧拉：先积分速度，再积分位置 |
| 碰撞检测 | 圆-圆 / 矩形-矩形（最小穿透轴）/ 圆-矩形（最近点 + 圆心陷入兜底），统一返回「由 A 指向 B 的法向 + 穿透深度」 |
| 求解 | 8 次顺序冲量；低速接触把恢复系数置 0（避免抖动）；摩擦用库仑模型并以法向冲量夹紧 |
| 位置修正 | `depth - slop` 按逆质量比例分配，`correction = 0.7` |
| 静息 | 接触中且速度 < 26 px/s 时速度乘 0.55，< 3.2 px/s 直接归零 |
| 事件 | 每步记录最大法向撞击速度，供伤害、音效、粒子、震屏共用 |

**为什么不用旋转刚体**：旋转需要角动量、惯性张量、接触点力矩与稳定性处理，成本与调试难度陡增。
本作把「结构坍塌」交给**构件破坏 + 重力**表达：击碎承重柱后，上层构件自然下落砸向目标，
既保留了《愤怒的小鸟》的核心爽感，又让模拟在 Node 中高速可复现（关卡搜索依赖这一点）。

---

## 四、状态与确定性

`simulation.saveState()` / `loadState()` 把「可变状态」序列化为普通对象：

```js
{ phase, score, shotsLeft, shotsUsed, targetsDestroyed, blocksDestroyed,
  acc, flightTime, restTime,
  bodies: [{ x, y, vx, vy, hp, removed }, ...] }   // 索引对应 registry
```

`registry` 是**只增不减**的刚体登记表（地面 + 关卡构件 + 历次投射物），
因此被摧毁的刚体也能按索引还原。`simulation.clone()` = 新建同关卡模拟器 + `loadState`。

这是关卡搜索（`tools/level-check.js`）能以毫秒级速度尝试上万种发射组合的原因，
也是「相同种子 + 相同操作 → 完全相同结果」这条测试能成立的原因。

---

## 五、渲染要点

文件：`js/engine/renderer.js`

- **逻辑分辨率 1280×720**，`resize()` 计算 `viewScale / viewX / viewY`，实现 letterbox 等比缩放与 HiDPI；
  `screenToWorld()` 负责把指针坐标换算回逻辑坐标（输入与渲染共用同一套变换）。
- **背景按主题缓存**到离屏 canvas（`bgCache[theme|quality]`），每帧只做一次 `drawImage`；
  五个主题（`gobi / campus / lab / nuclear / sunrise`）各有天空渐变、光晕、山脊剪影与专属剪影（帐篷、教学楼、实验台、蘑菇云）。
- **构件绘制**：玻璃（半透明 + 高光）、木板（渐变 + 木纹）、石头（渐变 + 去重后的石斑）、钢材（金属渐变 + 铆钉）；
  `hp/maxHp < 0.75` 时按比例绘制 1~3 条确定性裂纹。
- **弹弓与瞄准**：木架 + 前后皮筋夹住校徽，拖动时徽章随皮兜移动；
  力度环、角度虚线、`78% 29°` 文字提示与点阵预测轨迹共同构成瞄准反馈。
- **纸张质感与暗角**：用一次性生成的噪点 pattern 与径向渐变叠加，统一 1950 年代「旧纸」调性。

---

## 六、音频要点

文件：`js/core/audio.js`（全部实时合成，零音频文件）

- `tone()`：振荡器 + 增益包络（可带滤波器与频率滑音）；
- `noise()`：1.2 秒噪声缓冲 + 双二阶滤波器（高通/带通/低通 + 扫频）；
- 音效表 `SFX`：点击、翻页、开合、**旁白铺底弦乐 + 纸张摩擦**（`narration-open` / `paper`）、拉弓、发射、撞击（按强度）、玻璃碎裂、木板断裂、石头崩裂、命中目标、任务达成、失败、收到下一封；
- 背景音乐：校歌《永恒的东风》（郭沫若词 / 吕骥曲）主旋律，1=F，12 个乐句 × 16 步，
  外加每 8 步的低音长音，用「提前 1.2 秒排程」的调度器循环，
  质量设为 `high` 时额外叠加高八度轻音。
- 任何环节失败（浏览器不支持 / 上下文被挂起）都静默降级，不影响玩法。

---

## 七、扩展指南

### 1. 新增一个关卡

```js
// js/data/levels.js
{
    id: 6,
    theme: 'gobi',                       // 复用已有主题，或在 renderer.js 里加新主题
    title: { zh: '第六封密信 · …', en: 'Letter 6 · …' },
    // ===== 旁白引入（E-6 ~ E-8）：3~5 行，只作暗示 =====
    narration: { zh: ['…', '…', '…'], en: ['…', '…', '…'] },
    // ===== 密信三段式（E-11 / T-2）=====
    background: { zh: ['…', '…', '…'], en: ['…', '…', '…'] },   // 历史背景，≥3 段
    mission: { zh: '在 N 次投掷机会之内，…', en: 'Within N throws, …' },
    strategy: { zh: ['角度 …', '瞄 …'], en: ['…', '…'] },        // 可执行：角度/力度/瞄准点/连锁顺序
    // ===== 关卡剧情与结语（结算后可在「档案」重读）=====
    story: { zh: ['…', '…', '…'], en: ['…', '…', '…'] },
    epilogue: { zh: ['…'], en: ['…'] },
    shots: 3,
    starScores: [500, 800, 1000],        // 递增，且不超过理论最高分
    bodies: [
        boxOn(820, GY, 40, 130, 'wood'),
        circleOn(860, GY - 160, 22, 'target')
    ]
}
```

然后：

```bash
node tools/level-check.js --level 6      # 验证合法性与可通关性
npm test                                 # 数据校验测试会立刻覆盖新关卡
```

最后把搜索得到的参考路径补进 `tests/levels.test.js` 的 `REFERENCE_PATHS`。

**叙事注意**：`Levels.validate()` 会连叙事契约一起校验——密信三段式是否齐全、行动建议是否可执行，
以及**旁白是否越线**（`narrationViolations()`：不得出现数字、具体地名 / 机构名、真实人物姓名与玩法提示）。

**布局注意**：`boxOn(x, 底边 y, w, h, 材质)` / `circleOn(x, 底边 y, r, 材质)` 都以「底边对齐」定位，
避免手工算半高。`Levels.validate()` 会检查越界、陷入地面与**初始重叠**——初始重叠会导致开局抖动甚至爆炸。
可到达范围：投掷物满蓄力射程约 1050px（从 x≈122 起算），因此 x>1180 的区域基本只适合作装饰。

### 2. 新增材质

在 `js/data/materials.js` 中加入：

```js
brick: {
    id: 'brick', label: { zh: '砖', en: 'Brick' },
    density: 0.0008, restitution: 0.12, friction: 0.7,
    hp: 800, threshold: 150, damageScale: 0.2, score: 110, destructible: true
}
```

`hp` 是耐久，`threshold` 是造成伤害所需的最低撞击速度，`damageScale` 是伤害系数：
最终伤害 = `max(0, 撞击速度 - threshold) × damageScale × min(2.5, 对方质量 / 自身质量)`。
调参时用 `tools/level-check.js` 反复验证，避免出现「打不动的柱子」或「一碰就碎的塔」。

### 3. 新增机制

游戏规则**只写在** `js/engine/simulation.js`。例如要实现「风力」：

1. 在 `World` 或 `Simulation.fixedStep()` 中给动态刚体加水平加速度；
2. 在 `renderer` 里画风向标（只读 `sim.level.wind`）；
3. 在 `levels.js` 中给关卡加 `wind` 字段；
4. 跑 `npm test` 与 `npm run check:levels` 确认关卡仍然可通关。

### 4. 替换美术资源

若后续接入 AI 生成的场景图：把图片放进 `assets/`，在 `renderer.background()` 中改为
`ctx.drawImage(img, 0, 0)`（首次加载后仍写入 `bgCache`），构件贴图则在 `drawBox()` 中按材质替换。
注意保留碰撞盒与视觉的一致性，`Levels.validate()` 只校验碰撞盒。

---

## 八、测试与工具链

| 文件 | 作用 |
|------|------|
| `tools/lib/load-game.js` | 用 `vm` 在 Node 中按浏览器顺序加载 7 个纯逻辑模块，返回 `C1958` 命名空间 |
| `tests/physics.test.js` | 物理引擎单元测试 |
| `tests/simulation.test.js` | 游戏规则、确定性与状态存取测试 |
| `tests/levels.test.js` | 关卡数据校验 + 参考路径回归 |
| `tests/save.test.js` | 存档逻辑（含 localStorage 替身与降级路径） |
| `tools/level-check.js` | 关卡可通关性束搜索，兼作调参工具 |
| `tools/serve.js` | 零依赖静态服务器（本地预览 / 手机同网段试玩） |
| `tools/build.js` | 打包 `dist/` + SHA-256 清单 + zip |

---

## 九、编码约定

- 纯逻辑模块统一使用 `(function (global) { ... })(globalThis)` 包裹，挂载到 `global.C1958`；
- 不使用 ES Module / 打包器，保证 `index.html` 在 `file://` 与任意静态服务器下都能直接运行；
- 所有面向玩家的文案都走 `I18n`，禁止在逻辑中硬编码中文；
- 一切可变状态集中在 `Simulation` 内，渲染层只读；
- 新增关卡/材质必须补测试，并保证 `npm run verify` 全绿。
