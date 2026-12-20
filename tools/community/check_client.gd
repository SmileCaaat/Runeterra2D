extends SceneTree

## Run from the build tool with --main-pack. Resolve the packaged database,
## raw metadata and imported scenes without reading from the workspace.
func _initialize() -> void:
	call_deferred("_verify")


func _verify() -> void:
	if ProjectSettings.get_setting("application/config/custom_user_dir_name", "") != "GemheartPlaytest" \
			or ProjectSettings.has_setting("autoload/_mcp_game_helper"):
		_fail("Playtest data directory or autoload list is wrong")
		return
	for key in ["res://data/source/stage_layout_profiles.csv",
			"res://assets/vfx/ryze_skills/Ryze_Shield/spritesheet.json",
			"res://assets/vfx/ryze_replicas/meshes/ryze_base_w_rune_mesh.json"]:
		if not FileAccess.file_exists(key):
			_fail("Missing exported metadata: " + key)
			return
	for scene_path in ["res://scenes/adventure/world_map.tscn", "res://scenes/adventure/city.tscn",
			"res://scenes/adventure/duel.tscn", "res://scenes/adventure/report.tscn",
			"res://DNF_Style_Prototype.tscn"]:
		if not load(scene_path) is PackedScene:
			_fail("Missing exported scene: " + scene_path)
			return
	var hero: Node = load("res://scenes/units/ryze.tscn").instantiate()
	root.add_child(hero)
	await process_frame
	for path in ["Shield", "TBuff"]:
		var sprite := hero.get_node(path) as AnimatedSprite3D
		if not sprite or not sprite.has_meta("vfx_atlas_region_scale"):
			_fail("Missing packed atlas scale for " + path)
			return
		var scale_ratio: Vector2 = sprite.get_meta("vfx_atlas_region_scale")
		if not scale_ratio.is_finite() or scale_ratio.x <= 0.0 or scale_ratio.y <= 0.0:
			_fail("Invalid packed atlas scale for " + path)
			return
	hero.queue_free()
	for i in 3:
		await process_frame
	print("PLAYTEST_OK map city duel report training atlas")
	quit()


func _fail(reason: String) -> void:
	push_error(reason)
	quit(2)
