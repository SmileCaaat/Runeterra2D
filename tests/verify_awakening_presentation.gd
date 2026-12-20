extends SceneTree

const Mode = AwakeningCutInManager.Frequency
var failures: Array[String] = []
var layer: AwakeningCutInManager
var mage: AwakeningCutInProfileDefinition
var fighter: AwakeningCutInProfileDefinition


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	change_scene_to_file("res://DNF_Style_Prototype.tscn")
	await scene_changed
	current_scene.set_physics_process(false)
	var hud := current_scene.get_node("BattleHUD") as BattleHUD
	var roster := hud.get_roster_panel()
	roster.set_roster(&"enemy", [&"ryze"])
	var enemy := current_scene.get_node("Characters/RosterRyzeRed")
	current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	layer = root.get_node("AwakeningCutIn") as AwakeningCutInManager
	var db := CombatData.database()
	mage = db.get_awakening_cutin_profile_for_skill(&"ryze_desperate_power")
	fighter = db.get_awakening_cutin_profile_for_skill(&"garen_seven_seas")
	_check(layer.frequency == Mode.SMART and layer.voice_enabled, "smart defaults")
	_check(mage.voice_volume_db < fighter.voice_volume_db and fighter.voice_volume_db < 0, "voice mix")
	_check(layer.request_skill(mage.skill_id), "first portrait")
	_check(not layer.request_skill(mage.skill_id), "duplicate within batch")
	_check(layer.request_skill(mage.skill_id, {"source": enemy}), "enemy mirror")
	_check(layer.request_skill(fighter.skill_id), "simultaneous ally")
	layer._process(0.11)
	_check(layer.active_slots.size() == 3 and layer.voice_play_count == 1, "one voice per batch")
	_check(layer.voice_player.stream.resource_path == mage.audio_path, "first voice wins")
	_check(is_equal_approx(layer.voice_player.volume_db, mage.voice_volume_db), "authored gain")
	_check(layer.active_slots[1].right_side and mage.faction == "friendly", "mirror does not mutate database")
	_check_layout("first rendered frame", 3)
	_check(not layer.request_cutin(mage), "no repeat immediately after batch")
	layer.reset_encounter(true)
	_check(layer.voice_player.playing and layer.active_slots.is_empty() and layer.pending_requests.is_empty(), "report keeps only the spoken line")
	layer.reset_encounter()
	_check(not layer.voice_player.playing, "new encounter clears previous audio")

	# Advance the manager clock without waiting 90 real seconds for repeat protection.
	# Finish each output first so the real-time audio mixer cannot affect the test.
	_play(mage)
	layer._process(2.0)
	_check(not layer.request_cutin(fighter), "different hero inside global gap")
	layer._process(5.0)
	_play(fighter)
	_check(layer.voice_play_count == 1, "independent global voice gap")
	layer._process(20.0)
	_check(not layer.request_cutin(mage), "same-side portrait gap")
	layer._process(20.0)
	_play(mage)
	_check(layer.portrait_play_count == 3 and layer.voice_play_count == 1, "voice still cooling")
	layer._process(46.0)
	_play(mage)
	_check(layer.portrait_play_count == 4 and layer.voice_play_count == 2, "voice recovered")
	_check(layer.pending_requests.is_empty() and is_zero_approx(layer.darken.color.a), "no replay or dimming")
	layer.reset_encounter()
	_check_preferences(hud)
	_check_aspects()
	layer.reset_encounter()
	_check(layer.frequency == Mode.EVERY and not layer.voice_enabled, "settings survive encounter")
	layer.frequency = Mode.SMART
	layer.voice_enabled = true
	_check(layer.request_skill(mage.skill_id), "new encounter")
	await create_timer(0.28).timeout
	_check(layer.portrait_play_count == 1 and layer.active_slots.size() == 1, "clean pool reuse")
	await create_timer(mage.total_duration()).timeout
	_check(layer.active_slots.is_empty(), "automatic retirement")
	print("AWAKENING_PRESENTATION failures=", failures)
	await preload("res://tests/support/combat_teardown.gd").release(self, current_scene)
	quit(0 if failures.is_empty() else 2)


func _play(profile: AwakeningCutInProfileDefinition) -> void:
	_check(layer.request_cutin(profile), "accepted %s" % profile.id)
	layer._process(0.11)
	layer._clear_output()


func _check_preferences(hud: BattleHUD) -> void:
	var row := hud.get_debug_drawer().get_node("AIDebugPanel/VBox/Body/Awakening")
	var frequency := row.get_node("Frequency") as OptionButton
	var voice := row.get_node("Voice") as CheckBox
	_check(frequency.item_count == 3 and frequency.selected == Mode.SMART and voice.button_pressed, "HUD defaults")
	frequency.item_selected.emit(Mode.EVERY)
	_check(layer.request_cutin(mage) and layer.request_cutin(mage), "every cast")
	layer._process(0.11)
	voice.button_pressed = false
	_check(not layer.voice_enabled and not layer.voice_player.playing, "live mute")
	_check(layer.request_cutin(mage), "queued before off")
	frequency.item_selected.emit(Mode.OFF)
	_check(voice.disabled and not layer.request_cutin(fighter) and layer.active_slots.is_empty()
			and layer.pending_requests.is_empty(), "off cancels queued and live")
	frequency.item_selected.emit(Mode.EVERY)
	_play(mage)
	_check(not voice.disabled and layer.voice_play_count == 1, "mute remains in effect")


func _check_aspects() -> void:
	var profiles: Array[AwakeningCutInProfileDefinition] = []
	var original_size := layer.slot_root.size
	for count in range(1, 5):
		profiles.append(mage if count % 2 == 1 else fighter)
		layer.preview_static(profiles)
		for size: Vector2 in [Vector2(1920, 1080), Vector2(2560, 1080), Vector2(1024, 768), Vector2(720, 1280)]:
			layer.slot_root.size = size
			_check_layout("%s at %s" % [count, size], count)
	layer.slot_root.size = original_size


func _check_layout(label: String, count: int) -> void:
	var canvas := layer.slot_root.size
	var others: Array[Rect2] = []
	_check(layer.active_slots.size() == count, "%s count" % label)
	for slot: AwakeningCutInSlot in layer.active_slots:
		var rect := slot.get_rect()
		_check(slot.visible and absf(rect.size.x / rect.size.y - 308.0 / 560.0) < 0.001, "%s aspect" % label)
		_check(rect.position.y >= canvas.y * 0.14 and rect.end.y < canvas.y * 0.86, "%s HUD safe" % label)
		_check(rect.end.x < canvas.x * 0.24 or rect.position.x > canvas.x * 0.76, "%s center clear" % label)
		for other: Rect2 in others:
			_check(not rect.intersects(other), "%s overlaps" % label)
		others.append(rect)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
