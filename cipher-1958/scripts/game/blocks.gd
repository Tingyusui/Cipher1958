# 《密信·1958》Godot 原型 —— 构件集合与几何查询
#
# 关卡层的「构件名册」：负责按关卡定义生成 C1958Block、销毁时登记、以及轨迹预测
# 需要的「某点是否撞上构件」查询。
#
# 为什么查询不用 physics space：预测轨迹每帧要问 30 次，直接遍历十几个构件的
# 形状既省一次空间查询，也避免把「刚被摧毁但还没释放」的构件算进去。
class_name C1958Blocks
extends Node2D

## 构件被摧毁（转发给关卡层记分）
signal block_destroyed(payload: Dictionary)
## 构件发生有效撞击（转发给关卡层播声音与尘土）
signal block_impacted(payload: Dictionary)

const BOX_SCENE := preload("res://scenes/game/block.tscn")

var blocks: Array[C1958Block] = []


## 按关卡定义生成全部构件。
func spawn(definitions: Array) -> void:
	clear()
	for index in definitions.size():
		var definition: Dictionary = (definitions[index] as Dictionary).duplicate()
		if not definition.has("id"):
			definition["id"] = "%s_%d" % [definition.get("material", "wood"), index]
		var block := BOX_SCENE.instantiate() as C1958Block
		add_child(block)
		block.configure(definition)
		block.destroyed.connect(_on_block_destroyed)
		block.impacted.connect(func(payload: Dictionary) -> void: block_impacted.emit(payload))
		blocks.append(block)


func clear() -> void:
	for block in blocks:
		if is_instance_valid(block):
			block.queue_free()
	blocks.clear()


## 还活着的构件（已摧毁的不算）。
func alive() -> Array[C1958Block]:
	var out: Array[C1958Block] = []
	for block in blocks:
		if is_instance_valid(block) and block.is_alive():
			out.append(block)
	return out


## 场上还剩几个目标物。
func targets_left() -> int:
	var count := 0
	for block in alive():
		if block.material_id == "target":
			count += 1
	return count


## 所有活着的构件是否都已静止（速度低于阈值）。
func is_quiet(rest_speed: float) -> bool:
	for block in alive():
		if block.sleeping:
			continue
		if block.linear_velocity.length() > rest_speed:
			return false
	return true


## 某点（含半径 pad）是否落在任何活着的构件上；命中则返回该构件。
## 对应 H5 `World.overlapsPoint`，用于轨迹预测的提前截断。
func hit_at(point: Vector2, pad: float) -> C1958Block:
	for block in alive():
		if block.shape_kind == "circle":
			if point.distance_squared_to(block.position) <= (block.radius + pad) ** 2:
				return block
		else:
			var half := block.display_size / 2.0 + Vector2(pad, pad)
			if absf(point.x - block.position.x) <= half.x and absf(point.y - block.position.y) <= half.y:
				return block
	return null


func _on_block_destroyed(payload: Dictionary) -> void:
	block_destroyed.emit(payload)
