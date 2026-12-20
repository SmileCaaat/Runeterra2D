extends SceneTree


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var packed := load("res://scenes/units/ryze.tscn") as PackedScene
	if packed == null:
		push_error("Ryze audio verification requires the authored Ryze scene")
		quit(1)
		return
	var actor := packed.instantiate() as CharacterBody3D
	root.add_child(actor)
	await process_frame
	var controller := actor.get_node_or_null("RyzeSkillController") as RyzeSkillController
	var database: CombatDatabase = CombatData.database()
	var pool := actor.get_node_or_null("Audio/SFXPool") as Node3D
	var passed := controller != null and database != null and pool != null
	var profile_ids: Dictionary = {}
	var failures: Array[String] = []
	if passed:
		for event_id: StringName in controller.SFX_VARIANTS:
			var variants: Array = controller.SFX_VARIANTS[event_id]
			passed = passed and not variants.is_empty()
			for profile_id_value: Variant in variants:
				var profile_id := StringName(profile_id_value)
				profile_ids[profile_id] = true
		for profile_id: StringName in profile_ids:
			var profile := database.get_asset_profile(profile_id)
			var stream := load(profile.audio_path) as AudioStream if profile != null else null
			var valid_profile := profile != null and profile.asset_type == "audio" and stream != null
			if not valid_profile:
				failures.append("profile:%s type=%s stream=%s" % [profile_id, profile.asset_type if profile != null else "null", stream != null])
			passed = passed and valid_profile
		for event_id: StringName in controller.SFX_VARIANTS:
			# The mixer throttles by wall clock, not by playback state.
			var group := controller._audio_mix_group(event_id)
			if not group.is_empty():
				var next_play := int(controller._audio_group_next_usec.get(group, 0))
				while Time.get_ticks_usec() < next_play:
					await process_frame
			var played := controller.play_sfx_event(event_id, actor.global_position)
			if played and not group.is_empty() and controller.play_sfx_event(event_id, actor.global_position):
				failures.append("missing throttle:%s" % event_id)
				passed = false
			if not played:
				failures.append("event:%s" % event_id)
			passed = played and passed
			for child: Node in pool.get_children():
				if child is AudioStreamPlayer3D:
					(child as AudioStreamPlayer3D).stop()
	print("RYZE_AUDIO passed=%s events=%d unique_profiles=%d scene_anchors=%s failures=%s" % [passed, controller.SFX_VARIANTS.size(), profile_ids.size(), pool != null, failures])
	actor.queue_free()
	quit(0 if passed else 1)
