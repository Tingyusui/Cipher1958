# 《密信·1958》正式 Godot 工程

用 Godot 4.7.2 导入本目录的 `project.godot`，选中「密信·1958」运行。拆开书桌上的大信封，从《一车红砖》开始校史主线。右上角齿轮打开设置。

完成主线第 3 封《屋顶电台》和第 6 封《护芯》后，回书桌各读一封邀请信。点「收好」后，桌上依次多出「戈壁来信」和「同窗来信」两个小信封。三个信封各自投递下一封密信，可随时换线。

打开公文包，按索引签查阅主线档案与回函。每完成一封支线密信，后盖就多挂一枚勋章。点开勋章可在下方读到那次任务的回忆，点「放回」或按 Esc 收起。回函和勋章上的「任务回忆」可重玩对应任务。

请从仓库根目录运行命令：

```bash
npm run mission:new -- rongjin my-mission
npm run mission:preview -- rongjin/my-mission  # 单包预览只用内存存档，无需先完成主线
npm run godot:formal   # 正式书桌
npm run godot:demo     # 原五关可玩 Demo
npm run godot:verify
```

[工程规范](../DEVELOPMENT_PLAN.md)包含三人分支、任务包接口、集成与导出步骤。视觉和叙事以[根 README](../README.md)为准。
