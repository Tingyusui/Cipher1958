# 《密信·1958》正式 Godot 工程

用 Godot 4.7.2 导入本目录的 `project.godot`，选中「密信·1958」运行。书桌信封负责投递当前来信，公文包收录已完成任务的回函，齿轮打开与 Demo 共用的信纸设置。正式版默认投递《交接回执》，可完整体验拾信、拆封、行动、纸质结算与公文包回函。

请从仓库根目录运行命令：

```bash
npm run mission:new -- rongjin my-mission
npm run mission:preview -- rongjin/my-mission
npm run godot:formal   # 正式版与最简样板
npm run godot:demo     # 原五关可玩 Demo
npm run godot:verify
```

[工程规范](../DEVELOPMENT_PLAN.md)包含三人分支、任务包接口、集成与导出步骤。视觉和叙事以[根 README](../README.md)为准。
