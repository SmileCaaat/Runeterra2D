extends SceneTree

const SOURCE_ROOT := "res://assets/vfx/ryze_skills"
const OUTPUT_PATH := SOURCE_ROOT + "/ryze_skill_vfx_frames.tres"
const OUTPUT_UID := "uid://bjujrhb8prp6w"
const LOOPED := {"W_loop": true, "Ryze_Shield": true}
const RUNTIME_ANIMATIONS := {"Ryze_Shield": true, "T_Buff": true, "impact": true}
const ANCHOR_ONLY_ANIMATIONS := ["projectile", "Spell1_Q", "Spell2_W", "Spell3_E", "Spell4_R_winddown", "W_loop"]


func _initialize() -> void:
	var runtime_only := OS.get_cmdline_user_args().has("--runtime")
	var output_path := OUTPUT_PATH
	if runtime_only:
		output_path = SOURCE_ROOT + "/ryze_runtime_vfx_frames.tres"
	var library := SpriteFrames.new()
	library.clear_all()
	if library.has_animation(&"default"):
		library.remove_animation(&"default")
	var total_frames := 0
	if runtime_only:
		var placeholder_image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		placeholder_image.fill(Color.TRANSPARENT)
		var placeholder_texture := ImageTexture.create_from_image(placeholder_image)
		for anchor_animation: String in ANCHOR_ONLY_ANIMATIONS:
			var anchor_name := StringName(anchor_animation)
			library.add_animation(anchor_name)
			library.add_frame(anchor_name, placeholder_texture)
			library.set_animation_speed(anchor_name, 24.0)
			library.set_animation_loop(anchor_name, false)
	var folders := DirAccess.get_directories_at(SOURCE_ROOT)
	folders.sort()
	for folder_name: String in folders:
		if runtime_only and not RUNTIME_ANIMATIONS.has(folder_name):
			continue
		var folder := SOURCE_ROOT.path_join(folder_name)
		if not FileAccess.file_exists(folder.path_join("spritesheet.json")) \
				or not FileAccess.file_exists(folder.path_join("spritesheet.png")):
			continue
		var data := _read_json(folder.path_join("spritesheet.json"))
		var atlas := load(folder.path_join("spritesheet.png")) as Texture2D
		if data.is_empty() or atlas == null:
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
		var raw_frames: Variant = data.get("frames", null)
		if raw_frames is Dictionary:
			for frame_key: String in raw_frames:
				entries.append(raw_frames[frame_key] as Dictionary)
		elif raw_frames is Array:
			for raw_entry: Variant in raw_frames:
				if raw_entry is Dictionary:
					entries.append(raw_entry)
		entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("sourceFrameIndex", a.get("index", 0))) < int(b.get("sourceFrameIndex", b.get("index", 0)))
		)
		for entry: Dictionary in entries:
			var rect := entry.get("frame", {}) as Dictionary
			var frame_texture := AtlasTexture.new()
			frame_texture.atlas = atlas
			frame_texture.filter_clip = true
			frame_texture.region = Rect2(
				float(rect.get("x", 0)) * region_scale.x,
				float(rect.get("y", 0)) * region_scale.y,
				float(rect.get("w", 0)) * region_scale.x,
				float(rect.get("h", 0)) * region_scale.y,
			)
			frame_texture.margin = Rect2()
			var duration_ms := float(entry.get("duration", entry.get("duration_ms", data.get("duration_ms", 100))))
			library.add_frame(animation_name, frame_texture, duration_ms / 1000.0 * 24.0)
			total_frames += 1
	var save_error := ResourceSaver.save(library, output_path)
	if save_error != OK:
		push_error("Could not save %s: %s" % [output_path, error_string(save_error)])
		quit(1)
		return
	if not runtime_only and not _restore_output_uid(output_path, OUTPUT_UID):
		push_error("Could not restore stable UID for %s" % output_path)
		quit(1)
		return
	print("Built %d Ryze skill VFX animations / %d frames -> %s" % [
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
