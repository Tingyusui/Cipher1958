# 《密信·1958》Godot 原型 —— 玩法常量（单一出处）
#
# 数值全部对齐 h5-demo/js/engine/simulation.js 的常量表；Godot 侧不再自研求解器，
# 因此这里只保留「玩法」常量，物理参数（重力 980、120 Hz）写在 project.godot。
#
# 重力换算：H5 用 1560 px/s²；Godot 默认 980，故 gravity_scale = 1560 / 980。
extends RefCounted

# ------------------------------------------------------------ 物理
## 重力倍率：980 × 1.591… = 1560，与 H5 的 world.gravity 同值
const GRAVITY_SCALE := 1560.0 / 980.0
## 线性阻尼（0 表示不额外衰减；H5 用「低速静息阻尼」由 Godot 的休眠承担）
const LINEAR_DAMP := 0.0
## 角阻尼：略微抑制打转，让堆叠更快安静下来
const ANGULAR_DAMP := 0.6

## 碰撞层：3 = 地形 / 静态件，1 = 动态构件（关卡结构），2 = 投射物
const LAYER_TERRAIN := 1 << 2
const LAYER_DYNAMIC := 1 << 0
const LAYER_PROJECTILE := 1 << 1
## 动态构件与谁碰：彼此、地形、投射物、弹弓底座
const MASK_DYNAMIC := LAYER_DYNAMIC | LAYER_TERRAIN | LAYER_PROJECTILE
## 投射物与谁碰：地形与动态构件（投射物之间不互撞，与 H5 一致）
const MASK_PROJECTILE := LAYER_DYNAMIC | LAYER_TERRAIN

# ------------------------------------------------------------ 世界
## 单屏逻辑分辨率
const WORLD := Vector2(1280, 720)
## 横向世界长度：目标区在单屏之外
const WORLD_WIDTH := 2240.0
## 开场目标展示与弹弓待发机位
const OVERVIEW_CAMERA := Vector2(1600, 360)
const SLING_CAMERA := Vector2(640, 360)
const INTRO_HOLD := 5.0
const INTRO_PAN_TIME := 1.6
const CAMERA_RETURN_TIME := 0.9
const CAMERA_FOLLOW_SPEED := 8.0
## 缺省地面高度
const DEFAULT_GROUND_Y := 620.0
## 缺省弹弓锚点
const DEFAULT_ANCHOR := Vector2(215, 470)

# ------------------------------------------------------------ 弹弓
## 物理固定步长（秒）—— 与 project.godot 的 physics_ticks_per_second=120 一致
const FIXED_DT := 1.0 / 120.0
## 最大拉伸距离（像素）
const MAX_DRAG := 132.0
## 满蓄力初速度（像素 / 秒）
const MAX_SPEED := 1600.0
## 小于此拉伸距离视为取消发射
const MIN_DRAG := 10.0
## 投射物半径
const PROJECTILE_R := 16.0
## 可以在弹弓附近多大范围内开始拖拽
const GRAB_RADIUS := 300.0
## 轨迹预测的最大点数与采样间隔（每 N 个固定步取一个点）
## 地图拉长后目标在 1.2 秒左右的飞行距离上，30 点只覆盖前半程，
## 因此放宽到 72 点（约 1.2 秒），让辅助线能落到前段标识架上。
const PREDICT_POINTS := 72
const PREDICT_STRIDE := 2

# ------------------------------------------------------------ 结算
## 每剩余一发的奖励分
const LEFT_SHOT_BONUS := 250
## 单发最长结算时间（秒）
const SHOT_TIMEOUT := 8.0
## 最后一发的最长结算时间（秒）：最后一发要等全场静止才判负（失稳结构可能慢塌），
## 永远静不下来的刚体靠这个超时兜底强制结算
const LAST_SHOT_TIMEOUT := 60.0
## 判定静止的速度阈值（像素 / 秒）
const REST_SPEED := 26.0
## 连续静止多久算结算完成（秒）
const REST_TIME := 0.5
## 场上没有投射物时的静息判定时间（秒）
const REST_TIME_NO_PROJECTILE := 0.25
## 出界回收的余量（像素）
const OUT_OF_BOUNDS_MARGIN := 500.0
## 音效预算：每 1/8 秒最多 3 声撞击
const IMPACT_SOUND_WINDOW := 0.125
const IMPACT_SOUND_BUDGET := 3
