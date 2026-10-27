# 协作与改动追踪规则 · 《密信·1958》

> 这份文件写给**在本仓库动手的人与 agent**。它只管一件事：**每次功能改动都要留下可追溯的记录**。
> 视觉与叙事怎么做，看 [`README.md`](README.md)（唯一的执行标准）；进度怎么看，看 [`board/index.html`](board/index.html)。

---

## 1. 先认清仓库里有三条线

| 目录 | 是什么 | 当前状态（详见看板） |
|------|--------|----------------------|
| `cipher-1958/` | Godot 历史骨架 | 暂停独立开发，交付路线见 DEVELOPMENT_PLAN.md |
| `cipher-1958-demo/` | Godot 可玩实现（正式交付演进基础） | 已按 v0.2 返工完成：内建物理、书桌 / 信封三态 / 弹弓关卡 / 档案 / 设置齐全 |
| `h5-demo/` | 零依赖 H5 可玩原型，玩法内核最完整 | 玩法可用，P1/P2/P3/P4 界面待同步；与 Godot 端的数据由 `npm run godot:parity` 逐值守住 |
| `board/` + `tools/` + `CHANGELOG.md` | 进度看板、校验脚本、功能改动台账 | 本次建立 |

`README.md` 的契约**同时约束**上面三个工程：只改一端会让验收项「两工程行为一致」失守。

---

## 2. 硬性流程：任何功能改动都要走完这五步

1. **读契约**：先在 `README.md` 找到本次改动对应的条款（如 `E-1`、`M-5`、`G-4`）。与契约冲突时，**先改 README 再改代码**。
2. **改代码**：改动尽量收敛在一处（玩法规则只在 `h5-demo/js/engine/simulation.js` 这类单一入口里改）。
3. **登记台账**：在根目录 [`CHANGELOG.md`](CHANGELOG.md) 的日期分组下追加一条 `CHG-xxxx` 记录：

   ```
   - CHG-0022 | feat | h5-demo | 信件界面删除关卡选择，改为只展示队首密信 | clauses=E-1,E-2 | commit=pending | evidence=npm --prefix h5-demo run verify
   ```

   - 编号**只增不改**，历史记录不得改写；
   - 未提交时写 `commit=pending`，提交后回填 sha；
   - 改 UI / 叙事时 `clauses=` 必填；行为类改动写 `evidence=`（怎么验证的）；
   - 纯杂务、合并、忽略规则写进文末「免登记提交」表，不要污染台账。
4. **跑校验**：

   ```bash
   npm run track:check                 # 台账校验：有没有功能改动没登记
   npm --prefix h5-demo run verify     # 动了 H5 就跑：单元测试 + 关卡可通关性；TODO 为未完成契约
   npm run godot:verify                # 动了 Godot 原型就跑：静态检查 + 与 H5 逐值比对 + 5 关可通关性
   ```

5. **刷新看板**：如果改动影响进度或契约达标判断，同步更新 [`board/status.js`](board/status.js) 里对应条目，然后：

   ```bash
   npm run board                       # 重跑自检并生成看板数据
   ```

---

## 3. 提交信息规范

台账校验脚本按提交信息识别「功能类提交」，所以提交信息必须是：

```
feat(h5-demo): 信件界面改为单一密信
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
| `npm --prefix h5-demo run verify` | H5：单元测试 + 关卡可通关性验证 |
| `npm run godot:check:demo` | Godot 原型：静态检查（逐脚本解析 + 带 autoload 的完整上下文加载） |
| `npm run godot:parity` | 两工程数据一致性：材质 / 关卡布局 / 叙事文本 / 玩法常量逐值比对 |
| `npm run godot:arena` | Godot 原型：无渲染自检 + 5 关可通关性（`--static` / `--level N` 可裁剪） |
| `npm --prefix h5-demo start` | 本地预览 H5 原型（默认 8080） |

---

*动手前读契约，动手后留记录。*
