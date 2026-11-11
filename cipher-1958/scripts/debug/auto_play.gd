# 《密信·1958》Godot 原型 —— 自动打靶（无渲染自检 / 演示）
#
# 用途有三：
#   1）`tools/godot-arena.sh --level N --shots "角度:力度;..."` 无渲染跑一局，验证关卡可通关；
#   2）在编辑器里把本脚本挂到 level.tscn 的 AutoPlay 节点上，可以直接看自动演示；
#   3）自检脚本（scripts/debug/test_runner.gd）用它做「可通关性」回归。
#
# 它只调用 C1958Level 的公开接口（aim_with_angle / launch / snapshot），
# 不碰物理细节 —— 也就是说：自动打靶与玩家手打走的是同一条代码路径。
extends Node

signal finished(report: Dictionary)

## 等待物理推进的帧数上限（120 Hz 下 1 帧 = 1/120 秒）
## 最后一发最长可以结算 60 秒（LAST_SHOT_TIMEOUT），帧预算要留够
const FRAME_BUDGET := 8000

var shots: Array = []          # [{angle: float, power: float}, ...]
var rounds := 1
var max_seconds := 65.0
var verbose := false


## 跑一局（可重试 rounds 次，取第一次达成的结果）。
func run(level: Node, script_shots: Array, tries: int = 1, quiet: bool = false) -> Dictionary:
	shots = script_shots
	rounds = maxi(1, tries)
	verbose = not quiet
	var level_id := int(level.level.get("id", 1))
	var outcome := {"level": level_id, "won": false, "tries": 0, "snapshots": []}

	for attempt in rounds:
		level.restart()
		# 重开后先让世界安静一会儿再出手：旧构件 queue_free 帧末才生效，
		# 新结构的堆叠也需要时间进入休眠；帧数不够时同一路径在不同尝试里会走出两种结果
		# （刚体堆叠对初始微扰敏感）。12 帧 = 0.1 秒，实测足以让各次尝试逐分一致。
		for i in 12:
			await get_tree().physics_frame
		var snapshots: Array = []
		for shot in shots:
			if level.phase == "won" or level.phase == "lost":
				break
			snapshots.append(await _fire(level, float(shot["angle"]), float(shot["power"])))
		outcome["tries"] = attempt + 1
		outcome["snapshots"] = snapshots
		outcome["score"] = level.score
		outcome["stars"] = level.stars() if level.phase == "won" else 0
		outcome["shots_used"] = level.shots_used
		outcome["targets_left"] = level.blocks.targets_left()
		if level.phase == "won":
			outcome["won"] = true
			break
		if not quiet:
			print("  第 %d 次未达成：剩余设施 %d，战果 %d" % [attempt + 1, outcome["targets_left"], outcome["score"]])
	if verbose:
		print("  关卡 %d → %s（用了 %d 次尝试）" % [level_id, "任务达成" if outcome["won"] else "未达成", outcome["tries"]])
	finished.emit(outcome)
	return outcome


func _fire(level: Node, angle: float, power: float) -> Dictionary:
	level.aim_with_angle(angle, power)
	if not level.launch():
		return level.snapshot()
	var elapsed := 0.0
	var frames := 0
	while elapsed < max_seconds and frames < FRAME_BUDGET:
		await get_tree().physics_frame
		elapsed += C1958Constants.FIXED_DT
		frames += 1
		if level.phase == "ready" or level.phase == "won" or level.phase == "lost":
			break
	var snapshot: Dictionary = level.snapshot()
	if verbose:
		print("    %5.1f° %4.0f%% → 战果 %d，剩余设施 %d，机会 %d" % [
			angle, power * 100.0, snapshot["score"], snapshot["targets_left"], snapshot["shots_left"]
		])
	return snapshot
