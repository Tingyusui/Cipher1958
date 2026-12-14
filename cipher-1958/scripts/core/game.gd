## 书桌导航与当前任务会话。玩法规则由任务场景维护。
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

## 选中的桌面信封决定线路，每次开信都重新读取该线队首。
var letter_route := C1958Missions.MAIN
var letter_id: int = 0
## 关卡内当前的密信 ID
var level_id: int = 0
## 设置界面被打开前所在场景名（返回时用）
var return_to: String = "menu"
var _mission_reported := false
var _quitting := false


func _ready() -> void:
	get_tree().auto_accept_quit = false
	if not OS.has_feature("editor"):
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mission="):
			_preview.call_deferred(arg.trim_prefix("--mission="), false)
			return
		if arg.begins_with("--probe-mission="):
			_preview.call_deferred(arg.trim_prefix("--probe-mission="), true)
			return
		if arg == "--probe-entry":
			_probe_entry.call_deferred()
			return
		if arg == "--demo":
			_demo.call_deferred()
			return


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit.call_deferred()


func quit(exit_code := 0) -> void:
	if _quitting:
		return
	_quitting = true
	var tree := get_tree()
	Sfx.stop_all()
	tree.unload_current_scene()
	# 停播指令由音频线程异步消费，关闭前给它时间释放播放资源。
	await tree.create_timer(0.10, true, false, true).timeout
	tree.quit(exit_code)


func _probe_entry() -> void:
	var tree := get_tree()
	for _frame in 12:
		await tree.process_frame
	var scene := tree.current_scene
	if scene == null or scene.scene_file_path != SCENES["menu"]:
		push_error("正式版未进入默认主场景")
		quit(1)
		return
	print("ENTRY_OK ", scene.scene_file_path)
	quit()


func _demo() -> void:
	var demo := load("res://scripts/data/levels.gd") as GDScript
	Save.use_memory_only()
	C1958Missions.use_fixture(demo.list())
	goto("menu")


func _preview(key: String, probe: bool) -> void:
	var mission := C1958Missions.load_package(key)
	if mission.is_empty():
		quit(1)
		return
	Save.use_memory_only()
	C1958Missions.use_fixture([mission])
	Save.accept_invitation(C1958Missions.route_for(mission.id))
	if not start_level(mission.id):
		quit(1)
		return
	if probe:
		await get_tree().scene_changed
		var tree := get_tree()
		var scene := tree.current_scene
		await tree.process_frame
		await tree.physics_frame
		if not is_instance_valid(scene) or tree.current_scene != scene:
			push_error("任务入口未保持可用：%s" % key)
			quit(1)
			return
		print("MISSION_OK ", key)
		quit()


# ============================================================ 跳转

func goto(scene_name: String) -> void:
	var path := str(SCENES.get(scene_name, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		push_error("未登记的场景：%s" % scene_name)
		return
	get_tree().paused = false
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("无法打开场景：%s (%s)" % [path, error_string(error)])
	elif scene_name != "level":
		level_id = 0
		if scene_name == "menu":
			letter_route = C1958Missions.MAIN
			letter_id = 0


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
	return Save.queue_head(letter_route)


## 按稳定 ID 取来信资料。
func letter(id: int) -> Dictionary:
	return C1958Missions.get_level(id)


## 从书信、档案或开发预览打开任务包。
func start_level(id: int) -> bool:
	var mission := C1958Missions.get_level(id)
	var path := str(mission.get("scene", ""))
	if path.is_empty() or not ResourceLoader.exists(path, "PackedScene"):
		push_warning("任务不存在或场景不可用：%d" % id)
		return false
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("无法打开任务 %d：%s" % [id, error_string(error)])
		return false
	level_id = id
	_mission_reported = false
	get_tree().paused = false
	return true


## 当前场景或它的子节点可提交一次结果。失败可记录尝试，只有成功才归档。
func finish_mission(source: Node, won: bool, details: Dictionary = {}) -> Dictionary:
	if _mission_reported or not _owns_mission(source):
		return {}
	_mission_reported = true
	var result := {"won": won}
	if C1958Missions.get_level(level_id).get("scored", false):
		result["score"] = details.get("score", 0)
		result["stars"] = details.get("stars", 0)
	return Save.record_result(level_id, result)


func restart_mission(source: Node) -> bool:
	return _owns_mission(source) and start_level(level_id)


func leave_mission(source: Node) -> void:
	if _owns_mission(source):
		goto("menu")


func _owns_mission(source: Node) -> bool:
	var scene := get_tree().current_scene
	return level_id > 0 and is_instance_valid(source) and scene != null \
		and (source == scene or scene.is_ancestor_of(source)) \
		and scene.scene_file_path == C1958Missions.get_level(level_id).get("scene", "")


## 打开信封界面：只认存档队首（E-2）。
func open_envelope(route: String = C1958Missions.MAIN) -> void:
	var head := Save.queue_head(route)
	if head == 0:
		return          # 全部送达：由调用方给提示（M-5），不跳转
	letter_route = route
	letter_id = head
	goto("envelope")


# ============================================================ 公共措辞（README §5.2）

## 「第 N 封密信」——禁止出现「第 N 关」
static func letter_label(id: int) -> String:
	var order := C1958Missions.ids(C1958Missions.route_for(id)).find(id) + 1
	return "第%s封密信" % cn_number(order if order > 0 else id)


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


static func cn_number(value: int) -> String:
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
