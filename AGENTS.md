# 协作与改动追踪规则 · 《密信·1958》

> 这份文件写给**在本仓库动手的人与 agent**。它只管一件事：**每次功能改动都要留下可追溯的记录**。
> 视觉与叙事怎么做，看 [`README.md`](README.md)（唯一的执行标准）；进度怎么看，看 [`board/index.html`](board/index.html)。

---

## 1. 先认清仓库里有三条线

| 目录 | 是什么 | 当前状态（详见看板） |
|------|--------|----------------------|
| `cipher-1958/` | Godot 历史骨架 | 暂停独立开发，交付路线见 DEVELOPMENT_PLAN.md |
| `cipher-1958-demo/` | Godot 正式版与可玩 Demo | 共用美术和界面；正式版投递最简样板，Demo 保留五封弹弓任务 |
| `h5-demo/` | 冻结的历史 H5 原型 | 2026-10-29 起停止维护，不再同步或作为默认验证依赖 |
| `board/` + `tools/` + `CHANGELOG.md` | 进度看板、校验脚本、功能改动台账 | 本次建立 |

2026-10-29 用户决定：**只维护 `cipher-1958-demo/`**。H5 与历史 Godot 骨架均冻结。正式任务各自在所属作者分支制作，按 [工程规范](DEVELOPMENT_PLAN.md) 进入发行顺序表。

---

## 2. 硬性流程：任何功能改动都要走完这五步

1. **读契约**：先在 `README.md` 找到本次改动对应的条款（如 `E-1`、`M-5`、`G-4`）。与契约冲突时，**先改 README 再改代码**。
2. **改代码**：共享框架与各任务包分开。各作者将任务内容集中在自己的目录内，分支制作与集成登记规则见 [工程规范](DEVELOPMENT_PLAN.md)。
3. **登记台账**：在根目录 [`CHANGELOG.md`](CHANGELOG.md) 的日期分组下追加一条 `CHG-xxxx` 记录：

   ```
   - CHG-xxxx | feat | cipher-1958-demo | 档案单页展示任务完成回函 | clauses=B-2,B-6 | commit=pending | evidence=npm run godot:verify
   ```

   - 编号**只增不改**，历史记录不得改写；
   - 未提交时写 `commit=pending`，提交后回填 sha；
   - 改 UI / 叙事时 `clauses=` 必填；行为类改动写 `evidence=`（怎么验证的）；
   - 纯杂务、合并、忽略规则写进文末「免登记提交」表，不要污染台账。
4. **跑校验**：

   ```bash
   npm run track:check                 # 台账校验：有没有功能改动没登记
   npm run godot:verify                # 动了 Godot 原型就跑：静态检查 + 数据/界面/导航 + 当前演示可通关性
   ```

5. **刷新看板**：如果改动影响进度或契约达标判断，同步更新 [`board/status.js`](board/status.js) 里对应条目，然后：

   ```bash
   npm run board                       # 重跑自检并生成看板数据
   ```

---

## 3. 提交信息规范

台账校验脚本按提交信息识别「功能类提交」，所以提交信息必须是：

```
feat(cipher-1958-demo): 档案改为单页完成回函
fix(cipher-1958-demo): 修正设置场景路径
docs: 补充旁白引入的写法约束
```

- 类型前缀取值：`feat` `fix` `perf` `refactor` `ui` `narrative` `docs` `chore`；
- `feat` / `fix` / `perf` / `refactor` 开头的提交**必须**在台账里有对应记录（否则 `npm run track:check` 报错并列出该提交）；
- 作用域建议写工程名，便于看板按区域统计。

---

## 4. 不要做的事

- ❌ 改了功能但不在 `CHANGELOG.md` 登记 —— 校验会失败，看板指标会变红；
- ❌ 手改 `board/generated.js` —— 它是 `tools/board-gen.js` 的生成物，下次生成会覆盖；人工数据写在 `board/status.js`；
- ❌ 为了通过校验而把提交塞进「免登记提交」表 —— 那张表只给杂务用；
- ❌ 在看板里写没有证据的进度 —— 事实类数字必须来自脚本现场跑出来的结果。

---

## 5. 常用命令一览

| 命令 | 作用 |
|------|------|
| `npm run track:check` | 校验功能改动是否都已登记 |
| `npm run track:strict` | 同上，但把 `commit=pending` 也视为错误（发版前用） |
| `npm run board` | 重跑自检并生成 `board/generated.js`，然后打开 `board/index.html` |
| `npm run board:fast` | 只更新 git / 台账 / 代码规模，跳过自检（约 1 秒） |
| `npm run godot:check:demo` | Godot 原型：静态检查（逐脚本解析 + 带 autoload 的完整上下文加载） |
| `npm run godot:arena` | Godot 原型：无渲染自检 + 当前演示参考路径（`--static` / `--level N` 可裁剪） |

---

*动手前读契约，动手后留记录。*
