# 书法字体说明、补字与字表查询

本文说明《密信·1958》H5 里书法字体（书体坊「郭沫若书法字体」）的**接入方式**、
**补字方案**、**换字体步骤**，以及**怎么查某个字能不能用书法字体**。
Godot 原型共用同一套字体与同一份子集，规则见文末「两端共用」。

- 字表清单（机器可读，agent 直接用这个）：[`assets/font-charset.json`](../assets/font-charset.json)
- 补字规格：[`tools/font-compose.spec.js`](../tools/font-compose.spec.js)
- 覆盖面审计：[`tools/font-audit.js`](../tools/font-audit.js)

---

## 一、字体在哪、怎么引用

**运行时不内嵌任何字体数据**，全部是 `url()` 外链引用：

```
h5-demo/
├── assets/
│   ├── font-charset.json          # 字表清单（652 KB，进版本库）
│   └── fonts/
│       ├── 郭沫若书法字体-subset.ttf   1.20 MB  首选，**进版本库**，实际下载的就是它
│       ├── 郭沫若书法字体-comp.ttf     6.26 MB  补字版，本地兜底（.gitignore）
│       └── 郭沫若书法字体.ttf          6.35 MB  原始版，最后兜底（.gitignore）
├── css/
│   ├── style.css                  # ← @font-face + --font-calligraphy 唯一定义处
│   └── game.css                   # #game-canvas 暴露字体栈给 JS 读取
└── js/
    ├── core/util.js               # NS.Util.canvasFont() 运行时读字体栈
    └── engine/renderer.js         # Canvas 文字用它
```

引用链（`css/style.css`）：

```css
@font-face { font-family: 'GuoMoruoSubset'; src: url('../assets/fonts/郭沫若书法字体-subset.ttf') format('truetype'); }
@font-face { font-family: 'GuoMoruo';       src: url('../assets/fonts/郭沫若书法字体-comp.ttf')   format('truetype'); }
@font-face { font-family: 'GuoMoruoRaw';    src: url('../assets/fonts/郭沫若书法字体.ttf')       format('truetype'); }

:root {
    --font-calligraphy: 'GuoMoruoSubset', 'GuoMoruo', 'GuoMoruoRaw', 'KaiTi', 'STKaiti', '楷体', serif;
    --font-title: var(--font-calligraphy);
}
```

字体栈**只在这里定义一次**。Canvas 内文字不另写一份，而是由 `#game-canvas` 的
`font-family` 暴露、JS 用 `getComputedStyle` 在运行时读出来，因此 CSS 与 JS 不会不同步。

### 为什么是三条 @font-face（而不是一条）

为了「子集缺失时自动兜底到完整版」。**三条必须用不同的 family 名**：
若都叫同一个名字，浏览器只会选中最后一条，并不会在下载失败时回退。
浏览器按字体栈顺序逐个尝试，前一个能加载就不会下载后面的 —— 正常页面只下载
**1.20 MB** 的子集。

### 为什么子集进版本库

完整字体 6.5 MB 仍然不进库；但子集只有 1.2 MB，且包含 H5 与 Godot 两端全部会渲染的字。
把它放进版本库后，新机器 `git clone` 下来就有书法体，不会因为「忘了手动拷字体」
而静默回退楷体。子集由工具链生成，**不要手改二进制**；改完文案或补字规格后重跑
`npm run font:all` 并提交新的子集。

---

## 二、补字方案 v2（16 个原字体未收录的字）

原字体共 5831 个字形，H5/Godot 文案里用到但原字体没有的 16 个字是：

```
你 内 哪 年 拿 捏 木 泥 目 磨 能 蘑 那 陌 难    ☰
```

`tools/font-compose.js` 从**同一款字体的已有字形**里取部件拼合，追加进字体，
输出 `郭沫若书法字体-comp.ttf`。它不做「换字」、不引入第二种字体，笔画风格与真迹一致。

### v1 的问题

v1 靠矩形 / 多边形**裁切**供体字取偏旁。自动描摹字体的偏旁常与主体连成一条轮廓，
裁切会把闭合笔画切成开口：

- 「捏」的扌从「打」上斜切，顶部留下肉眼可见的断口；
- 「捏」的右半用「日」+「土」拼，结构也错了（呈 = 口 + 王，不是日 + 土）；
- 「能」用「厶」+「月」+两个「匕」拼，部件比例和穿插关系很难调。

### v2 的原则

1. **优先整轮廓，不切笔画**：能按轮廓序号取的部件一律用 `pick.contours`，
   二次曲线原样保留；只有氵、艹、木这类与主体连成一条轮廓的部件才退回区域裁切。
2. **优先找「本来就是完整部件」的供体**：

   | 目标 | 供体 | 取法 |
   |------|------|------|
   | 捏 | 提 + 呈 | 提 #0 是独立扌；呈是独立字 |
   | 能 | 熊 | 熊 = 能 + 灬，取 #2~#8 |
   | 你 | 什 + 尔 | 什 #8 是独立亻 |
   | 内 | 冂 + 人 | 两个字都是独立字（v4 切冂方案已按用户要求回退） |
   | 陌 | 邝 + 百 | 邝 #0/#2 是右侧邑旁（回退版；左耳刀切法保留未启用） |
   | 难 | 又 + 焦 | 隹 0.62 宽、又 0.36；shearY=0.10 把四道横压平 |
   | 目 | 眼 | 眼 #2 是独立目 |

3. **横画斜率太大时用 shearY 竖向错切**：`shearY: k` 做 `y += k*(x-中心)`，
   只改横画斜率、竖画仍竖直。「难」的隹用 0.10 把四道横压平。
4. **实在无法整取的，沿笔缝描高分辨率曲线**：`pick.curve` 收一组 41 点折线，
   工具把它拆成逐段凸梯形、只保留曲线右侧（所以曲线可以是 S 形）。
   「那」就是这样从「挪」里切出来的：曲线沿扌与那之间的白缝走，只在两者真正
   连笔处穿过黑色；不用竖线、也不用「月」等单字拼。「哪」= 口 + 那。
   左耳刀的曲线切法保留在 `pick.side: 'left'` 里；当前 spec 的「陌」已回退到
   「邝」#0/#2 + 百，等有更干净的左耳供体再启用。
   曲线点位在 `font-compose.spec.js` 的 `NA_CURVE`，每 2.5% 高度一个点，
   改曲线只动这个数组。
5. 拼合坐标写在 `tools/font-compose.spec.js` 的 `dst`（排版框分数，y=0 在框底），
   调参用 `node tools/font-compose.js --dump 供体字` 看轮廓中心，再用
   `node tools/font-preview.js --grid` 出 PNG 对照。

### 补字工具的自检

`font-compose.js` 写出前会检查：表目录派生字段、无表越界/重叠、逐表校验和、
整文件校验和 `0xB1B0AFBA`、loca 单调且末项与 glyf 长度一致、16 个新码点经新 cmap
解析到非空轮廓、既有码点抽样映射不变。任何一项不过都不写文件。

`tests/font.test.js` 另外守住：

- 16 个字都在字体里、有非空轮廓、落在「密」的排版框内；
- 「那」必须用「挪 + 41 点 pick.curve」，不能退回「月」等单字拼；
- 「捏」必须是 2 条轮廓（独立扌 + 呈），防止退回 v1 的碎片拼装；
- 「能 / 难」轮廓数保持个位数（来自熊/焦去四点底）；
- 「陌」必须用「邝 + 百」的 #0/#2（回退版）；
- 「难」必须用「又 + 焦」的隹，宽度 0.60~0.64，且 shearY=0.10；
- 「内」必须用「冂 + 人」（v2 回退版）；
- H5 与 Godot 原型会渲染的字都能在字体里找到。

---

## 三、怎么换字体

1. 把新字体放进 `assets/fonts/`
2. 改 `css/style.css` 里 `@font-face` 的 `src`（url 路径）与 `font-family`（家族名）
3. 改 `--font-calligraphy`：把上一步的家族名排在第一位
4. 重新生成字表清单：`npm run font:manifest`
5. 如换了文件名，同步 `tools/build.js` 的 `FONT_CANDIDATES`、
   `tools/font-manifest.js` 的 `FONT_CHAIN`、`tools/font-audit.js` 的 `FONT_CANDIDATES`
   与 `cipher-1958-demo/scripts/core/fonts.gd` 的 `CALLIGRAPHY_CANDIDATES`
6. 跑 `npm run font:audit`：缺字会打印到「文件:行」

**JS 不用改**（这一步是重点：字体栈没有第二份副本）。

---

## 四、查字：某个字能不能用书法字体

清单是判断依据，不用去解析 6 MB 的 TTF。

### 命令行

```bash
cd h5-demo

# 查一串字（返回哪些有、哪些没有）
node tools/font-manifest.js --query 密信档案柜暂停蘑菇云

# 排查「未收录字」出现在源码哪里（判断是真渲染还是注释）
node tools/font-manifest.js --explain
node tools/font-manifest.js --explain 蘑        # 只看某个字

# 校验清单是否与字体文件一致（换过字体没重跑清单会被抓到）
npm run font:check

# 审计 H5 + Godot 两端「会渲染」的字是否都被字体收录（缺字退出码 1）
npm run font:audit
```

### 直接读 JSON（agent 推荐）

清单约 650 KB，**不要整个读进上下文**。用 jq 精确取：

```bash
# 1) 概览：可用码点数、覆盖的 CJK 字数、demo 缺字数量
jq '.summary' h5-demo/assets/font-charset.json

# 2) demo 用到但字体没有的字（当前为空；不为空时会回退楷体）
jq -r '.demoUsage.missing[] | "\(.char // .name)\tU+\(.cp|tostring)"' h5-demo/assets/font-charset.json

# 3) 判断某个字在不在字体里（退出码 0 = 在）
jq -e '.codepoints[] | select(.cp == 0x8611)' h5-demo/assets/font-charset.json >/dev/null && echo 有 || echo 没有

# 4) 按区块看有哪些字（人工浏览用）
jq -r '.unicodeBlocks[] | "\(.range)  \(.count)\t\(.chars)"' h5-demo/assets/font-charset.json

# 5) 只要汉字
jq -r '.unicodeBlocks[] | select(.block=="CJK Unified Ideographs") | .chars' h5-demo/assets/font-charset.json
```

### 清单字段

| 字段 | 含义 |
|------|------|
| `font` | 家族名、PostScript 名、版本、unitsPerEm、字形数（读自字体的 name/head/maxp 表） |
| `coverageSource` | 覆盖面判定依据：取字体栈所有字体的**并集**；含内置回退字体名 |
| `summary` | 各类计数（可用码点、CJK 数、demo 用字/缺字） |
| `files` | 每个字体文件的大小、字形数、**sha256**（核对是否换过） |
| `unicodeBlocks[]` | 按 Unicode 区块分组：`block`、`range`、`count`、`chars`（连成一串，便于阅读）、`codepoints` |
| `codepoints[]` | 扁平全量：`{cp, char, gid, inSubset}` |
| `demoUsage.missing[]` | **重点**：demo 用到但字体未收录的字（当前为 0） |
| `demoUsage.covered` | demo 用到且被收录的字（连成一串） |

> `demoUsage` 的统计范围是 `index.html + css/** + js/**`，且**已排除注释**、
> CSS 的 `url()`/`@font-face` 字体元数据与 `console.*` 调试输出 ——
> 只统计真正会渲染到界面上的文字，避免出现「注释里的字被算成缺字」的假阳性。
> Godot 端由 `tools/font-audit.js` 用同样口径扫描 `.gd/.tscn`（跳过注释、
> `print`/`push_*`/`RegEx.create_from_string` 与资源路径）。

---

## 五、当前字体的实际覆盖面

- **5839 个码点 / 5847 个字形**，其中 **CJK 统一表意文字 4898 个**
- 覆盖 27 个 Unicode 区块：Basic Latin 95、希腊字母 48、西里尔字母 66、
  拼音带调字母（ā ē ǎ ǖ 等）、制表符 76、数学符号 29、箭头、
  全套全角标点 98、日文假名（平假名 83 + 片假名 86）、注音符号 37 等
- **不含**：CJK 扩展 A/B、CJK 兼容汉字（F900 段）、韩文谚文、emoji
- 原字体缺的 16 个 demo 用字已由补字工具补入；**H5 demo 742/742 全覆盖**
- 审计结果：H5 会渲染的非 ASCII 字 647/647、Godot 原型 628/628 都被收录
- 子集 1129 个字形 / 1128 个码点，1.20 MB；H5 实际只下载这一份

> 注：源码注释、README、正则字面量里的生僻字（如 E-8 红线实名清单里的「吕骥」）
> 不算「会渲染」，不会被算作缺字，也不要求补入字体。

---

## 六、字体工具链

```bash
npm run font:all        # 一条命令跑完全链路（推荐）

# 等价于：
npm run font:repair     # ../郭沫若书法字体.ttf  -> assets/fonts/…-fixed.ttf    (修元数据)
npm run font:compose    # …-fixed.ttf            -> assets/fonts/…-comp.ttf     (补 16 个字)
npm run font:subset     # …-comp.ttf             -> assets/fonts/…-subset.ttf   (H5+Godot 用字)
npm run font:manifest   # 扫描字体              -> assets/font-charset.json     (出清单)
npm run font:audit      # H5 + Godot 缺字审计（缺字退出码 1）

npm run font:preview    # 拼字对照图（PNG，不经浏览器）
npm run font:verify     # font:check + font:audit
```

| 工具 | 作用 | 说明 |
|------|------|------|
| `tools/font-repair.js` | 修元数据 | 只改 OS/2、name、head 等表，**字形数据逐字节保留**；带自检 |
| `tools/font-compose.js` | 补字 | 从本字体取部件拼出 16 个缺字，追加字形、重建 glyf/loca/hmtx/cmap/maxp/head；带自检 |
| `tools/font-compose.spec.js` | 补字规格 | v2：优先整轮廓/独立部件，裁切只作最后手段 |
| `tools/font-subset.js` | 抽子集 | 按 H5 + Godot 实际用字裁剪；重建 cmap/loca/hmtx；带自检 |
| `tools/font-manifest.js` | 出清单 | 本页所述字表清单，另含 `--check` / `--query` / `--explain` |
| `tools/font-audit.js` | 缺字审计 | 扫描两端「会渲染」的字符串，逐码点核对；缺字打印文件:行 |
| `tools/font-preview.js` | 零依赖预览 | 直接把 TTF 轮廓光栅化成 PNG，逐字对照供体与拼合结果 |
| `tools/os2-ranges.js` | 位域定义 | OS/2 位号取自 OpenType 1.9.1 规范，供 repair 使用 |

所有工具都是**零依赖**（仅 Node 内置模块），与仓库「零 npm 依赖」的约定一致。

---

## 七、排查清单

| 现象 | 原因与处理 |
|------|-----------|
| 页面文字全是楷体，不是书法体 | `assets/fonts/郭沫若书法字体-subset.ttf` 不在。子集已进版本库，先检查是否被误删；重跑 `npm run font:all` |
| 下载量是 6 MB 而不是 1.2 MB | 子集被删了，回退到了完整版。跑 `npm run font:subset` |
| 个别字观感不一致 | 该字不在字体里，回退楷体。跑 `npm run font:audit` 看是不是漏字；用 `--query` 确认 |
| 补字有断口/结构不对 | 看 `font-compose.spec.js` 的供体与 `pick`；优先换独立轮廓供体，不要靠裁切硬切 |
| 换字体后清单对不上 | `npm run font:check` 会报错，重跑 `npm run font:manifest` |
| 改了文案后 `font:check` 报错 | 新文案用了新字：先看 `font:audit` 的缺字位置，能补就补，不能补就改文案；再跑 `font:all` |
| `dist/` 打开没有书法体 | `npm run build` 会自动带上子集；确认构建日志里的「字体 … KB」一行 |

---

## 八、两端共用

- H5 的 `@font-face` 与 Godot 的 `C1958Fonts.CALLIGRAPHY_CANDIDATES` 都以
  `郭沫若书法字体-subset.ttf` 为首选；子集同时包含两端会渲染的字。
- Godot 端的子集副本在 `cipher-1958-demo/assets/fonts/`，与 H5 的这份**逐字节相同**；
  更新子集后两边一起拷贝（Git 对相同内容只存一份 blob）。
- 两端都保留 `comp/fixed/raw` 作为本地兜底；它们不进版本库，缺失不影响运行。
- 改完字体后至少跑：
  ```bash
  npm --prefix h5-demo run font:all
  npm --prefix h5-demo run verify
  npm run godot:verify
  ```
