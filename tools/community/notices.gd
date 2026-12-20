extends SceneTree

## Save engine and third-party notices shipped by the installing Godot binary.
func _initialize() -> void:
	var file:=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	if file==null:
		quit(1)
		return
	file.store_line(Engine.get_license_text())
	for item: Dictionary in Engine.get_copyright_info():
		file.store_line("\n"+item.name)
		for part: Dictionary in item.parts:
			file.store_line("\n".join(part.copyright))
			file.store_line("License: "+part.license)
	var licenses:=Engine.get_license_info()
	for name: String in licenses:
		file.store_line("\n"+name+"\n")
		file.store_line(licenses[name])
	file.close()
	quit(0)
