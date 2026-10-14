# 书法字体说明与字表查询

本文说明《密信·1958》H5 里书法字体（书体坊「郭沫若书法字体」）的**接入方式**、
**换字体步骤**，以及**怎么查某个字能不能用书法字体**。

- 字表清单（机器可读，agent 直接用这个）：[`assets/font-charset.json`](../assets/font-charset.json)
- 生成/校验工具：[`tools/font-manifest.js`](../tools/font-manifest.js)

---

## 一、字体在哪、怎么引用

**项目不内嵌任何字体数据**，全部是 `url()` 外链引用：

```
h5-demo/
├── assets/
│   ├── font-charset.json          # 字表清单（小，进版本库）
│   └── fonts/                     # 字体二进制（大，.gitignore 忽略）
│       ├── 郭沫若书法字体-subset.ttf    931 KB  首选，实际下载的就是它
│       ├── 郭沫若书法字体-fixed.ttf     6.2 MB  修复版，子集缺失时兜底
│       └── 郭沫若书法字体.ttf           6.2 MB  原始版，前两者都缺失时兜底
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
@font-face { font-family: 'GuoMoruo';       src: url('../assets/fonts/郭沫若书法字体-fixed.ttf')  format('truetype'); }
@font-face { font-family: 'GuoMoruoRaw';    src: url('../assets/fonts/郭沫若书法字体.ttf')        format('truetype'); }

:root {
    --font-calligraphy: 'GuoMoruoSubset', 'GuoMoruo', 'GuoMoruoRaw', 'KaiTi', 'STKaiti', '楷体', serif;
    --font-title: var(--font-calligraphy);
}
```

字体栈**只在这里定义一次**。Canvas 内文字不另写一份，而是由 `#game-canvas` 的
`font-family` 暴露、JS 用 `getComputedStyle` 在运行时读出来，因此 CSS 与 JS 不会不同步。

### 为什么是三条 @font-face（而不是一条）

为了「子集缺失时自动兜底到完整版」。**三条必须用不同的 family 名**：
若都叫同一个名字，浏览器只会选中最后一条，并不会在下载失败时回退
（实测会直接去拉 6.5 MB 的原文件）。浏览器按字体栈顺序逐个尝试，
前一个能加载就不会下载后面的 —— 正常页面只下载 **931 KB** 的子集。

---

## 二、怎么换字体

1. 把新字体放进 `assets/fonts/`
2. 改 `css/style.css` 里 `@font-face` 的 `src`（url 路径）与 `font-family`（家族名）
3. 改 `--font-calligraphy`：把上一步的家族名排在第一位
4. 重新生成字表清单：`npm run font:manifest`
5. 如换了文件名，同步 `tools/build.js` 的 `FONT_CANDIDATES` 与
   `tools/font-manifest.js` 的 `FONT_CHAIN`

**JS 不用改**（这一步是重点：字体栈没有第二份副本）。

---

## 三、查字：某个字能不能用书法字体

清单是判断依据，不用去解析 6.5 MB 的 TTF。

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
```

### 直接读 JSON（agent 推荐）

清单约 650 KB，**不要整个读进上下文**。用 jq 精确取：

```bash
# 1) 概览：可用码点数、覆盖的 CJK 字数、demo 缺字数量
jq '.summary' h5-demo/assets/font-charset.json

# 2) demo 用到但字体没有的字（这些会回退楷体，别用在强调文字上）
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
| `demoUsage.missing[]` | **重点**：demo 用到但字体未收录的字 |
| `demoUsage.covered` | demo 用到且被收录的字（连成一串） |

> `demoUsage` 的统计范围是 `index.html + css/** + js/**`，且**已排除注释**、
> CSS 的 `url()`/`@font-face` 字体元数据与 `console.*` 调试输出 ——
> 只统计真正会渲染到界面上的文字，避免出现「注释里的字被算成缺字」的假阳性。

---

## 四、当前字体的实际覆盖面

- **5823 个码点**，其中 **CJK 统一表意文字 4883 个**（约常用汉字的九成）
- 覆盖 27 个 Unicode 区块：Basic Latin 95、希腊字母 48、西里尔字母 66、
  拼音带调字母（ā ē ǎ ǖ 等）、制表符 76、数学符号 29、箭头、
  全套全角标点 98、日文假名（平假名 83 + 片假名 86）、注音符号 37 等
- **不含**：CJK 扩展 A/B、CJK 兼容汉字（F900 段）、韩文谚文、`☰`、emoji

### demo 里字体未收录的字（15 个汉字 + 1 个符号）

```
你 内 哪 年 拿 捏 木 泥 目 磨 能 蘑 那 陌 难    ☰
```

这些字会沿字体栈回退到系统楷体，属**字体本身覆盖面所限**，子集化无法补足。
它们出现在剧情正文（如「默认」「水泥」）、界面按钮（如「拿起桌上的信」）、
关卡标题（如「蘑菇云升起」）、材质名（木板/目标物）、标题「密信·1958」的 `年` 字等处。

如果要把这些字也统一成书法风，只有两条路：

1. **换字**：改用字体收录的同义字（例如「蘑菇云」→ 需另找说法，可行度低）
2. **补字**：用字形工具给字体补上这些字（需授权与字形来源，成本高）

或者接受混排，仅通过字号/字距弱化观感差异。

---

## 五、字体工具链

```bash
npm run font:all        # 一条命令跑完全链路（推荐）

# 等价于：
npm run font:repair     # ../郭沫若书法字体.ttf  -> assets/fonts/…-fixed.ttf    (修元数据)
npm run font:subset     # …-fixed.ttf            -> assets/fonts/…-subset.ttf   (抽子集)
npm run font:manifest   # 扫描字体              -> assets/font-charset.json     (出清单)
npm run font:check      # 校验清单与字体是否一致
```

| 工具 | 作用 | 说明 |
|------|------|------|
| `tools/font-repair.js` | 修元数据 | 只改 OS/2、name、head 等表，**字形数据逐字节保留**；带自检 |
| `tools/font-subset.js` | 抽子集 | 按 demo 实际用字裁剪；重建 cmap/loca/hmtx；带自检 |
| `tools/font-manifest.js` | 出清单 | 本页所述字表清单，另含 `--check` / `--query` / `--explain` |
| `tools/os2-ranges.js` | 位域定义 | OS/2 位号取自 OpenType 1.9.1 规范，供 repair 使用 |

三个工具都是**零依赖**（仅 Node 内置模块），与仓库「零 npm 依赖」的约定一致。

---

## 六、排查清单

| 现象 | 原因与处理 |
|------|-----------|
| 页面文字全是楷体，不是书法体 | 字体文件不在 `assets/fonts/`。跑 `npm run font:all`；构建时会警告 |
| 下载量是 6.5 MB 而不是 931 KB | 子集被删了，回退到了完整版。跑 `npm run font:subset` |
| 个别字观感不一致 | 该字字体未收录，回退楷体。用 `--query` 确认，见第四节 |
| 换字体后清单对不上 | `npm run font:check` 会报错，重跑 `npm run font:manifest` |
| `dist/` 打开没有书法体 | `npm run build` 会自动带上字体；确认构建日志里的「字体 … KB」一行 |
