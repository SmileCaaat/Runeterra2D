extends SceneTree

## Run from the build tool with --main-pack. Resolve the packaged database,
## raw metadata and imported scenes without reading from the workspace.
func _initialize() -> void:
	call_deferred("_verify")


func _verify() -> void:
	var guild:=OS.get_cmdline_user_args().has("--guild-tour")
	var directory:="GemheartGuildTour" if guild else "GemheartPlaytest"
	if ProjectSettings.get_setting("application/config/custom_user_dir_name", "") != directory \
			or OS.get_user_data_dir().get_file()!=directory \
			or ProjectSettings.has_setting("autoload/GuildTour")!=guild \
			or FileAccess.file_exists("res://opening-1.bin")!=guild \
			or ProjectSettings.has_setting("autoload/_mcp_game_helper"):
		_fail("Playtest data directory or autoload list is wrong")
		return
	if guild:
		if change_scene_to_file(JourneyDirector.MAP)!=OK:
			_fail("Cannot open the guild map")
			return
		await scene_changed
		for i in 4:
			await process_frame
		var flow:=root.get_node("GameFlow") as JourneyDirector
		var clock:=root.get_node("Campaign") as CampaignClock
		var p:=clock.party()
		var b:Dictionary=p.company.band
		const R=preload("res://scripts/adventure/campaign/company_roster.gd")
		if p.at!="halls" or b.rank!=3 or R.headcount(p)!=12 or R.filled(b.posts)!=6 \
				or R.filled(R.ready(p,clock.world.tick))!=5 or not clock.residents.is_empty() \
				or flow.store.prefix!=CampaignStore.LOCAL:
			_fail("Guild preview opening or isolated save path is invalid")
			return
		unload_current_scene()
		await process_frame
	for key in ["res://data/source/stage_layout_profiles.csv",
			"res://assets/vfx/ryze_skills/Ryze_Shield/spritesheet.json",
			"res://assets/vfx/ryze_replicas/meshes/ryze_base_w_rune_mesh.json"]:
		if not FileAccess.file_exists(key):
			_fail("Missing exported metadata: " + key)
			return
	for scene_path in ["res://scenes/adventure/world_map.tscn", "res://scenes/adventure/city.tscn",
			"res://scenes/adventure/duel.tscn", "res://scenes/adventure/report.tscn",
			"res://scenes/adventure/field_battle.tscn", "res://scenes/adventure/relief_report.tscn",
			"res://scenes/ui/adventure/company_hall.tscn", "res://scenes/audio/travel_sound.tscn",
			"res://scenes/ui/adventure/caravan_ledger.tscn", "res://DNF_Style_Prototype.tscn"]:
		if not load(scene_path) is PackedScene:
			_fail("Missing exported scene: " + scene_path)
			return
	var plate := load("res://assets/ui/expedition/caravan_goods.png") as Texture2D
	if not plate or plate.get_size() != Vector2(1448, 1086):
		_fail("Missing or rescaled ledger sheet")
		return
	var faces:=load("res://assets/ui/expedition/wayfarers.png") as Texture2D
	if not faces or faces.get_width()!=faces.get_height() or faces.get_width()<1024:
		_fail("Missing or rescaled company faces")
		return
	var mix:=root.get_node("GameFlow/Sound")
	if mix._tracks.size()!=11 or mix.SOUNDS.size()!=17 or AudioServer.get_bus_index(&"Voice")<0:
		_fail("Incomplete sound bank")
		return
	for key: StringName in mix._tracks:
		var song: AudioStreamOggVorbis=mix._tracks[key].stream
		if not song or song.get_length()<5. or song.loop!=(key not in mix.CODAS):
			_fail("Invalid song or ambience "+key)
			return
	for cue in ["plate_fracture", "river_blessing"]:
		var stream := load("res://assets/audio/combat/%s.wav" % cue) as AudioStream
		if not stream or stream.get_length() < 0.9:
			_fail("Invalid combat cue: " + cue)
			return
	var frames := load("res://assets/vfx/garen_skills/garen_runtime_skill_vfx_frames.tres") as SpriteFrames
	if not frames or not _check_sheet(frames, &"spell2_JollyRoger", 13, 284, 2) \
			or not _check_sheet(frames, &"spell4_Anchor", 18, 433, 3):
		_fail("Packed combat atlas no longer matches the imported frame library")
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
	print("PLAYTEST_OK map city duel report training ledger company relief goods audio28 atlas")
	quit()


## Compare every source crop with the actual texture that shipped in the PCK.
func _check_sheet(frames: SpriteFrames, anim: StringName, count: int, height: int, rows: int) -> bool:
	if frames.get_frame_count(anim) != count:
		return false
	var cell := Vector2(128, float(height) / rows)
	for i in count:
		var tile := frames.get_frame_texture(anim, i) as AtlasTexture
		var at := Vector2(i % 8, floori(i / 8.0)) * cell
		if not tile or not tile.atlas or tile.atlas.get_size() != Vector2(1024, height) \
				or tile.margin != Rect2() or not tile.region.is_equal_approx(Rect2(at, cell)):
			return false
	return true


func _fail(reason: String) -> void:
	push_error(reason)
	quit(2)
