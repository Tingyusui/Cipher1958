# 《密信·1958》Godot 原型 —— 全局路由与状态（autoload 名：Game）
#
# 只做三件事，玩法规则一律不写在这里：
#   1）场景名 → 场景路径的跳转（含失败兜底，避免路径写错就黑屏）；
#   2）当前密信（队首）的读写与「上一封的临时上下文」（信封界面用）；
#   3）界面文案的几个公共措辞（T-1：包装后的说法只在这里定义一次）。
extends Node

## 场景名 → 场景文件。新增界面只改这张表。
const SCENES := {
	"menu": "res://scenes/menu/main_menu.tscn",
	"envelope": "res://scenes/menu/envelope.tscn",
	"archive": "res://scenes/menu/archive.tscn",
	"settings": "res://scenes/menu/settings.tscn",
	"level": "res://scenes/game/level.tscn",
	"test": "res://scenes/debug/test_runner.tscn",
}

## 信封界面的三个互斥状态（README §3.2 / E-3 ~ E-11）
enum LetterState { PICKUP, NARRATION, LETTER }

## 当前正在阅读的密信 id（1 基；0 表示未指定，由存档队首推导）
var letter_id: int = 0
## 关卡内当前的密信 id
var level_id: int = 0
## 设置界面被打开前所在场景名（返回时用）
var return_to: String = "menu"
## 由自检脚本驱动：非空时进入关卡后按脚本发射（见 scripts/debug/auto_play.gd）
var scripted_shots: Array = []


# ============================================================ 跳转

func goto(scene_name: String) -> void:
	var path := str(SCENES.get(scene_name, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		push_error("未登记的场景：%s" % scene_name)
		return
	get_tree().paused = false
	get_tree().change_scene_to_file(path)


## 打开设置界面，并记住来处（设置里的「返回」要回到原界面）。
func open_settings() -> void:
	return_to = current_scene_name()
	goto("settings")


## 当前场景在 SCENES 里的名字（设置界面的「返回」据此回到来处）。
## 靠 scene_file_path 反查：场景无需各自登记 meta，漏登记也不会静默退化成 menu。
func current_scene_name() -> String:
	var scene := get_tree().current_scene
	if scene == null:
		return "menu"
	for key: String in SCENES:
		if scene.scene_file_path == SCENES[key]:
			return key
	return "menu"


# ============================================================ 密信（队首）

## 队首密信 id；全部送达返回 0（M-5）。
func current_letter_id() -> int:
	return Save.queue_head()


## 取一封密信的完整定义（叙事 + 构件），越界夹到合法范围。
func letter(id: int) -> Dictionary:
	return C1958Levels.get_level(id)


## 进入关卡：记下关卡与来处，直接切场景（E-14：一步进关，不插居中浮层）。
func start_level(id: int) -> void:
	var mission := C1958Levels.get_level(id)
	var path := str(mission.get("scene", ""))
	if mission.is_empty() or path.is_empty() or not ResourceLoader.exists(path):
		push_warning("任务不存在或场景不可用：%d" % id)
		return
	level_id = id
	get_tree().paused = false
	get_tree().change_scene_to_file(path)


## 打开信封界面：只认存档队首（E-2）。
func open_envelope(id: int = 0) -> void:
	letter_id = id if id > 0 else current_letter_id()
	if letter_id == 0:
		return          # 全部送达：由调用方给提示（M-5），不跳转
	goto("envelope")


# ============================================================ 公共措辞（README §5.2）

## 「第 N 封密信」——禁止出现「第 N 关」
static func letter_label(id: int) -> String:
	var order := C1958Levels.ids().find(id) + 1
	return "第%s封密信" % _cn_number(order if order > 0 else id)


## 12345 → "12,345"
static func format_number(value: float) -> String:
	var digits := str(int(round(value)))
	var negative := digits.begins_with("-")
	if negative:
		digits = digits.substr(1)
	var groups := PackedStringArray()
	var end := digits.length()
	while end > 0:
		var start := maxi(0, end - 3)
		groups.append(digits.substr(start, end - start))
		end = start
	groups.reverse()
	return ("-" if negative else "") + ",".join(groups)


## 星级：★★★ / ★★☆
static func stars_text(stars: int) -> String:
	return "★".repeat(clampi(stars, 0, 3)) + "☆".repeat(3 - clampi(stars, 0, 3))


const _CN_DIGITS := ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九"]


static func _cn_number(value: int) -> String:
	if value <= 0:
		return _CN_DIGITS[0]
	if value < 10:
		return _CN_DIGITS[value]
	if value == 10:
		return "十"
	if value < 20:
		return "十" + _CN_DIGITS[value % 10]
	if value >= 100:
		return str(value)
	return _CN_DIGITS[value / 10] + "十" + (_CN_DIGITS[value % 10] if value % 10 != 0 else "")
