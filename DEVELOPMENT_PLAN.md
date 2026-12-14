# 《密信·1958》正式版工程规范

正式版基线为 `1.0.0-dev`。Godot 4.7.2、GDScript、Node 22+，完整回归另需 Bash 和 Python 3。在 Godot 导入正式版 `cipher-1958/project.godot` 或五关演示 `cipher-1958-demo/project.godot`。UI 与叙事契约见 [README](README.md)。

## 工程分工

| 路径 | 职责 |
| --- | --- |
| `cipher-1958/scenes/menu/`、`scripts/core/`、`scripts/ui/` | 书桌、密信、档案、设置、导航和存档 |
| `cipher-1958/missions/<作者>/<短名>/` | 单个任务包的来信、回函、独立场景、玩法脚本和专属资源 |
| `cipher-1958/missions/release_order.json` | 发行版投递顺序，由集成人维护 |
| `cipher-1958/selfcheck/`、`scenes/debug/` | 自动化与旧弹弓演示的回归入口 |

正式版从 Demo 继承书桌、信封、动画、纸质结算、档案、设置和美术资源。两个 Godot 项目可独立导入和运行。关卡制作与交付在正式工程进行，原五关演示留在独立 Demo 工程。H5 冻结。

- `npm run godot:formal` 或在 Godot 中运行项目，进入正式书桌。当前发行表投递 `framework/sample`（ID 9000），签收一次即可完成、归档和回忆。该样板保留在框架目录，由集成人随正式内容决定是否继续投递。
- `npm run godot:demo` 进入原 Demo，五封密信和弹弓玩法完整保留。Demo 使用独立的内存存档。

## 三人并行制作

| 负责人 | 分支 | 专属目录 | 稳定 ID |
| --- | --- | --- | --- |
| rongjin | `levels/rongjin` | `missions/rongjin/` | 10000–19999 |
| qp0901 | `levels/qp0901` | `missions/qp0901/` | 20000–29999 |
| flyto | `levels/flyto` | `missions/flyto/` | 30000–39999 |

各人从同一基线开始，可按需创建多个任务。作者分支只提交自己目录内的任务包，无须同步其他作者的分支。共享界面或工具改动独立提交给集成人，再让三条分支跟进共同基线。

### 首次发布分支（rongjin 执行一次）

在项目根目录运行下面的命令，将三条已创建的本地分支发布到团队远程仓库。分支已发布时，队友可以直接按下一节操作。

```bash
git push -u origin levels/rongjin levels/qp0901 levels/flyto
```

### 首次加入（每人切到自己的分支）

先用团队仓库地址克隆项目，已有本地副本时直接打开该目录。以下以 qp0901 为例，rongjin 和 flyto 把命令里的 `qp0901` 换成自己的名字。

```bash
git fetch origin
git switch --track origin/levels/qp0901
git status --short --branch
```

状态第一行应显示自己的分支。若本地已经有同名分支，直接运行 `git switch levels/qp0901`。之后每次开工前，在自己的分支运行 `git pull --ff-only` 同步已发布的改动。

### 创建、验证和提交任务

下面两条命令只在新建任务时使用。任务短名用小写英文、数字和连字符。

```bash
npm run mission:new -- qp0901 sample-name
npm run mission:preview -- qp0901/sample-name
```

创建命令会分配该作者目录的下一个 ID 并生成可点击的测试骨架。后续继续编辑这个任务目录即可。替换骨架、写完来信与回函后，将 `draft` 改为 `false`。预览可启动未排入发行顺序的任务，只使用内存存档。需要逐项测试开信或回函时，可在本地临时将待测的非草稿任务排入顺序表，验证后恢复顺序表。

准备提交时，先确认当前分支和变更范围，再只添加自己的任务目录。把示例任务名和提交说明换成这次的实际内容。

```bash
git status --short --branch
npm run catalog:check
npm run mission:check
git add -- cipher-1958/missions/qp0901/sample-name/
git diff --cached --name-only
git commit -m "narrative(cipher-1958): 完成示例任务的来信与玩法"
git push
```

确认待提交清单只有自己的任务包文件，提交后推送到自己的远程分支。任务完成时，把分支名和任务目录交给集成人安排合并。

## 任务包契约

- **P-1** 每个包必须有 `level.tscn` 和 `mission.json`。描述文件记录稳定整数 `id`、`draft`、`scored`、`replayable`，以及 `title.zh`、`background.zh`（至少三段）、`mission.zh`、`strategy.zh`（至少两条）、`reply.received/completed/note`。在 README 第 9 章登记省略策略提示的任务将 `strategy` 显式设为 `null`。登记采用简短回函的任务仅在 `reply.text` 写回函正文。
- **P-2** 场景根可使用 Godot 的 2D、3D 或界面节点。物理、镜头、输入、角色、HUD、局内状态和胜负由任务控制。专属资源随包提交；允许读取共享美术和主题，也可以实例化共用结算场景 `res://scenes/menu/mission_result.tscn`。投掷任务可使用 `res://scripts/mission_stage/stage_art.gd` 中的通用绘制。采用固定弹弓与跟弹镜头的投掷任务可继承 `res://scripts/mission_stage/throw_stage.gd`，各自定义场地、碰撞目标和规则。反重力等机制可用局部 `Area2D/Area3D`、物体参数或自有控制器。暂停使用场景内节点的处理模式；碰撞、输入与摄像机配置留在包内。任务脚本使用本地 `preload`，以任务根为生命周期边界，退出时释放外部连接或临时资源。
- **P-3** 包之间禁止引用、读取对方进度、跳转或依赖对方解锁。避免修改全局物理、`InputMap`、全局资源实例和设置。静态校验检查源码里可识别的资源路径，运行时拼接引用和全局副作用由评审核查。
- **P-4** 从当前场景或它的子节点调用 `Game.finish_mission(self, true)` 提交成功，或用 `false` 记录失败。计分任务可附加 `{"score": 1200, "stars": 3}`。同一次尝试只接收一次结果；成功才归档。用 `Game.restart_mission(self)` 重载当前任务，用 `Game.leave_mission(self)` 返回书桌。任务自行提供结算表现与退出按钮。退出未完成的任务后，下一次仍可从信封进入。
- **P-5** ID 一经采用永久保留。调整来信顺序不动 ID。下架只移除顺序表中的引用，保留任务包和 ID。彻底更换任务含义时新建任务包。分数、完成记录和回函查找都按稳定 ID。

## 集成与交付

1. 各作者在任务包内附简短验收说明，包含启动、失败（适用时）、重开、完成、归档及回忆（开启时）的操作。作者分支使用 `narrative(cipher-1958): …` 记录任务内容提交。功能台账编号由集成人在纳入正式内容时从根台账顺延分配，避免三人争用台账与顺序表。
2. 将三个分支的包分别合入共同基线，核对目录归属与任务 ID。共享框架改动仍按 [AGENTS.md](AGENTS.md) 流程单独登记。
3. 集成人按展示节奏排列 `release_order.json`，例如 `["qp0901/task-b", "rongjin/task-a", "flyto/task-c"]`。这个顺序只决定来信次序。重排、增补或删除投递项后，旧档继续按原 ID 对应。
4. 运行 `npm run verify`、`npm run board` 和发行前的 `npm run track:strict`。`mission:check` 逐包启动检查首帧，每项任务的完整完成路径按作者说明验证。现有 CI 运行目录、工具和台账校验，完整 Godot 检查在安装指定引擎的环境执行。
5. `npm run godot:pack` 生成 `build/Cipher1958.pck`，用于框架资源验收。安装匹配的 Godot 导出模板后可用 `npm run godot:export:windows` 导出 Windows 桌面包。交付发行包前复核发行表、字体、史料、资源授权，并在目标机器验证输入、窗口比例及性能。

正式版存档继续读取版本 1。读取顺序为正式存档、备份、原型目录中的旧存档；按字段清洗。写入先准备临时文件，再替换当前存档。原型的任务 ID 1–5 保留在旧档里，正式任务使用独立编号。
