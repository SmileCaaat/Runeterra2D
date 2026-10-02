extends SceneTree

const SOURCE_ROOT := "res://assets/vfx/garen_skills"
const OUTPUT_PATH := SOURCE_ROOT + "/garen_skill_vfx_frames.tres"
const OUTPUT_UID := "uid://nkv1ee1afy3v"
const LOOPED := {"spell2_JollyRoger": true, "spell3_OceanStorm": true}
const RUNTIME_ANIMATIONS := {"spell2_JollyRoger": true, "spell3_OceanStorm": true, "spell4_Anchor": true}
const RUNTIME_PLACEHOLDER_ANIMATIONS := ["spell5_Ghostship"]


func _initialize() -> void:
	var output_path := OUTPUT_PATH
	var runtime_only := false
	for argument: String in OS.get_cmdline_user_args():
		if argument == "--runtime":
			runtime_only = true
			output_path = SOURCE_ROOT + "/garen_runtime_skill_vfx_frames.tres"
		if argument.begins_with("--output="):
			output_path = argument.trim_prefix("--output=")
	var library := SpriteFrames.new()
	library.clear_all()
	if library.has_animation(&"default"):
		library.remove_animation(&"default")
	var total_frames := 0
	if runtime_only:
		var placeholder_image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		placeholder_image.fill(Color.TRANSPARENT)
		var placeholder_texture := ImageTexture.create_from_image(placeholder_image)
		for placeholder_animation: String in RUNTIME_PLACEHOLDER_ANIMATIONS:
			var animation_name := StringName(placeholder_animation)
			library.add_animation(animation_name)
			library.add_frame(animation_name, placeholder_texture)
			library.set_animation_speed(animation_name, 24.0)
			library.set_animation_loop(animation_name, false)
	var directories := DirAccess.get_directories_at(SOURCE_ROOT)
	directories.sort()

	for folder_name: String in directories:
		if runtime_only and not RUNTIME_ANIMATIONS.has(folder_name):
			continue
		var folder := SOURCE_ROOT.path_join(folder_name)
		var data := _read_json(folder.path_join("spritesheet.json"))
		var atlas := load(folder.path_join("spritesheet.png")) as Texture2D
		if data.is_empty() or atlas == null:
			push_error("Invalid skill VFX folder: %s" % folder_name)
			continue
		var source_image := Image.new()
		var image_error := source_image.load(ProjectSettings.globalize_path(folder.path_join("spritesheet.png")))
		if image_error != OK:
			push_error("Could not read source atlas size for %s: %s" % [folder_name, error_string(image_error)])
			continue
		var region_scale := Vector2(
			float(atlas.get_width()) / float(source_image.get_width()),
			float(atlas.get_height()) / float(source_image.get_height()),
		)

		var animation_name := StringName(folder_name)
		library.add_animation(animation_name)
		library.set_animation_speed(animation_name, 24.0)
		library.set_animation_loop(animation_name, LOOPED.has(folder_name))
		var entries: Array[Dictionary] = []
		var frame_map: Dictionary = data.get("frames", {})
		for frame_key: String in frame_map:
			entries.append(frame_map[frame_key] as Dictionary)
		entries.sort_custom(
			func(a: Dictionary, b: Dictionary) -> bool:
				return int(a.get("sourceFrameIndex", 0)) < int(b.get("sourceFrameIndex", 0))
		)
		for entry: Dictionary in entries:
			var rect_data: Dictionary = entry.get("frame", {})
			var texture := AtlasTexture.new()
			texture.atlas = atlas
			texture.filter_clip = true
			texture.region = Rect2(
				float(rect_data.get("x", 0)) * region_scale.x,
				float(rect_data.get("y", 0)) * region_scale.y,
				float(rect_data.get("w", 0)) * region_scale.x,
				float(rect_data.get("h", 0)) * region_scale.y,
			)
			texture.margin = Rect2()
			var frame_seconds := float(entry.get("duration", 100)) / 1000.0
			library.add_frame(animation_name, texture, frame_seconds * 24.0)
			total_frames += 1

	var save_error := ResourceSaver.save(library, output_path)
	if save_error != OK:
		push_error("Could not save skill VFX library: %s" % error_string(save_error))
		quit(1)
		return
	if not runtime_only and not _restore_output_uid(output_path, OUTPUT_UID):
		push_error("Could not restore stable UID for %s" % output_path)
		quit(1)
		return
	print("Built %d skill VFX animations / %d frames -> %s" % [
		library.get_animation_names().size(), total_frames, output_path,
	])
	quit(0)


func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


func _restore_output_uid(path: String, uid: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var text := file.get_as_text()
	file.close()
	var header := "[gd_resource type=\"SpriteFrames\" format=3]"
	if not text.begins_with(header):
		return false
	text = "[gd_resource type=\"SpriteFrames\" format=3 uid=\"%s\"]" % uid + text.substr(header.length())
	file = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	return file.get_error() == OK
