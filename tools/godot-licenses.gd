## 取本次构建引擎内置的署名和许可证，作为随包可直接打开的文本。
extends SceneTree


func _initialize() -> void:
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	if output == null:
		quit(1)
		return
	output.store_line("Godot Engine · https://godotengine.org/")
	output.store_line(Engine.get_license_text())
	for component: Dictionary in Engine.get_copyright_info():
		output.store_line("\n" + component.name)
		for part: Dictionary in component.parts:
			output.store_line(", ".join(part.files))
			output.store_line("\n".join(part.copyright))
			output.store_line(part.license)
	var licenses := Engine.get_license_info()
	for key: String in licenses:
		output.store_line("\n%s\n%s" % [key, licenses[key]])
	output.close()
	quit()
