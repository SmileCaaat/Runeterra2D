extends SceneTree

func _init() -> void:
	var database := CombatData.database()
	var ryze := database.get_unit(&"ryze") if database != null else null
	var q := database.get_skill_by_slot(&"ryze", 1) if database != null else null
	var r := database.get_skill_by_slot(&"ryze", 4) if database != null else null
	var q_event := database.get_animation_event(&"ryze", &"spell1", "hit") if database != null else null
	var w_event := database.get_animation_event(&"ryze", &"spell2", "hit") if database != null else null
	var e_event := database.get_animation_event(&"ryze", &"spell3", "hit") if database != null else null
	var w_root_rank := database.get_skill_effect_rank(&"ryze_w_root", 1) if database != null else null
	var scene := load("res://scenes/units/ryze.tscn") as PackedScene
	var roster_script := load("res://scripts/ui/training_roster_panel.gd")
	var valid := ryze != null and ryze.class_id == &"mage" and ryze.subclass_id == &"battlemage" \
		and q != null and is_equal_approx(q.cast_range, 5.5) and is_equal_approx(q.radius, 1.1) \
		and r != null and is_equal_approx(r.cast_range, 25.0) and q_event != null and w_event != null and e_event != null \
		and q_event.timing_mode == "seconds" and is_equal_approx(q_event.timing_value, 0.3) \
		and w_event.timing_mode == "seconds" and is_equal_approx(w_event.timing_value, 0.5) \
		and e_event.timing_mode == "seconds" and is_equal_approx(e_event.timing_value, 0.6) \
		and scene != null and roster_script != null \
		and w_root_rank != null and is_equal_approx(w_root_rank.control_duration, 1.0)
	print("RYZE_CONSTRUCTION data=%s q=%s r=%s scene=%s roster=%s" % [
		str(ryze != null), str(q != null), str(r != null), str(scene != null), str(roster_script != null),
	])
	if scene != null:
		var instance := scene.instantiate()
		root.add_child(instance)
		instance.call("apply_root", 0.5)
		valid = valid and bool(instance.call("is_rooted"))
		instance.call("tick_root", 0.6)
		valid = valid and not bool(instance.call("is_rooted"))
		var model := instance.get_node_or_null("RyzeModel") as Node3D
		var basic_preview := instance.get_node_or_null("CastVFXPreview/BasicProjectile") as AnimatedSprite3D
		var q_preview := instance.get_node_or_null("CastVFXPreview/QProjectile") as AnimatedSprite3D
		var e_preview := instance.get_node_or_null("CastVFXPreview/EProjectile") as AnimatedSprite3D
		var impact_preview := instance.get_node_or_null("CastVFXPreview/Impact") as AnimatedSprite3D
		var t_buff := instance.get_node_or_null("TBuff") as AnimatedSprite3D
		var shield := instance.get_node_or_null("Shield") as AnimatedSprite3D
		var t_buff_flip := instance.get_node_or_null("TBuffFlip") as AnimatedSprite3D
		var shield_flip := instance.get_node_or_null("ShieldFlip") as AnimatedSprite3D
		var outline_highlight := instance.get_node_or_null("OutlineHighlight") as Node3D
		valid = valid and model != null and outline_highlight != null and basic_preview != null and q_preview != null and e_preview != null and impact_preview != null
		var ryze_unshaded_material := false
		var readability := instance.get_node_or_null("UnitReadability")
		if model != null and readability != null and readability.has_method("_apply_toon_team_rim"):
			readability.call("_apply_toon_team_rim")
			var saw_surface := false
			var all_surfaces_unshaded := true
			for mesh_node: Node in model.find_children("*", "MeshInstance3D", true, false):
				var mesh := mesh_node as MeshInstance3D
				if mesh == null or mesh.mesh == null:
					continue
				for surface_index in mesh.mesh.get_surface_count():
					saw_surface = true
					var material := mesh.get_surface_override_material(surface_index) as ShaderMaterial
					all_surfaces_unshaded = all_surfaces_unshaded and material != null and material.shader != null and material.shader.code.contains("render_mode unshaded")
			ryze_unshaded_material = saw_surface and all_surfaces_unshaded
		valid = valid and ryze_unshaded_material
		valid = valid and StringName(model.get("current_animation")) == &"idle"
		var animation_map := model.get("animation_map") as Dictionary
		valid = valid and animation_map.get(&"spell4", &"") == &"Spell4_Idle" and animation_map.get(&"spell4_winddown", &"") == &"Ryze_Spell4_Winddown.anm"
		valid = valid and model.has_method("get_semantic_animation_length")
		valid = valid and is_equal_approx(q_preview.offset.x, -126.5) and is_equal_approx(q_preview.offset.y, 622.5)
		if instance.has_method("_update_projectile_facing"):
			q_preview.set_meta(&"authored_offset", q_preview.offset)
			instance.call("_update_projectile_facing", q_preview, Vector3.LEFT)
			valid = valid and q_preview.flip_h and is_equal_approx(q_preview.offset.x, 126.5)
			instance.call("_update_projectile_facing", q_preview, Vector3.RIGHT)
			valid = valid and (not q_preview.flip_h) and is_equal_approx(q_preview.offset.x, -126.5)
		valid = valid and t_buff != null and t_buff.autoplay == "T_Buff" and t_buff.animation == &"T_Buff"
		valid = valid and is_equal_approx(t_buff.position.x, -0.5198593) and is_equal_approx(t_buff.position.y, 5.23897) and is_equal_approx(t_buff.position.z, 1.8116592)
		valid = valid and shield != null and is_equal_approx(shield.position.x, -0.04285323) and is_equal_approx(shield.position.y, 0.91)
		valid = valid and t_buff_flip != null and t_buff_flip.flip_h and t_buff_flip.animation == &"T_Buff"
		valid = valid and is_equal_approx(t_buff_flip.position.x, 1.2798579) and is_equal_approx(t_buff_flip.position.y, 5.23897) and is_equal_approx(t_buff_flip.position.z, 1.8116592)
		valid = valid and shield_flip != null and shield_flip.flip_h and shield_flip.animation == &"Ryze_Shield"
		valid = valid and is_equal_approx(shield_flip.position.x, 0.7456173) and is_equal_approx(shield_flip.position.y, 0.91)
		if model != null and instance.has_method("_bind_self_vfx_anchors") and instance.has_method("_sync_t_buff_presentation"):
			instance.call("_bind_self_vfx_anchors")
			instance.desperate_timer = 1.0
			instance.supercharged_casts = 1
			instance.supercharged_timer = 1.0
			instance.set("_faces_left", true)
			instance.call("_sync_t_buff_presentation")
			instance.call("_sync_shield_presentation")
			valid = valid and t_buff.visible and not t_buff_flip.visible
			valid = valid and shield.visible and not shield_flip.visible
			var t_buff_anchor := t_buff.position
			var t_buff_frame := t_buff.frame
			var t_buff_frame_progress := t_buff.frame_progress
			shield.frame = mini(shield.sprite_frames.get_frame_count(&"Ryze_Shield") - 1, 12)
			shield.frame_progress = 0.4
			var shield_anchor := shield.position
			var shield_frame := shield.frame
			var shield_frame_progress := shield.frame_progress
			instance.set("_faces_left", false)
			instance.call("_sync_t_buff_presentation")
			instance.call("_sync_shield_presentation")
			valid = valid and t_buff.visible and not t_buff_flip.visible
			valid = valid and shield.visible and not shield_flip.visible
			valid = valid and t_buff.position.is_equal_approx(t_buff_anchor) and t_buff.frame == t_buff_frame
			valid = valid and is_equal_approx(t_buff.frame_progress, t_buff_frame_progress)
			valid = valid and shield.position.is_equal_approx(shield_anchor) and shield.frame == shield_frame
			valid = valid and is_equal_approx(shield.frame_progress, shield_frame_progress)
			instance.set("_faces_left", true)
			instance.call("_sync_t_buff_presentation")
			instance.call("_sync_shield_presentation")
			valid = valid and t_buff.visible and not t_buff_flip.visible
			valid = valid and shield.visible and not shield_flip.visible
			valid = valid and t_buff.position.is_equal_approx(t_buff_anchor) and t_buff.frame == t_buff_frame
			valid = valid and is_equal_approx(t_buff.frame_progress, t_buff_frame_progress)
			valid = valid and shield.position.is_equal_approx(shield_anchor) and shield.frame == shield_frame
			valid = valid and is_equal_approx(shield.frame_progress, shield_frame_progress)
			instance.desperate_timer = 0.0
			instance.supercharged_casts = 0
			instance.supercharged_timer = 0.0
		valid = valid and instance.has_method("has_super_armor") and outline_highlight != null
		valid = valid and instance.has_method("_on_character_model_animation_finished")
		# Retreat movement must face the travel vector, not the opponent it is
		# kiting away from; this guards against a backward Run animation.
		model.call("set_facing", Vector3.RIGHT)
		valid = valid and is_equal_approx(model.rotation.y, PI * 0.5)
		model.call("set_facing", Vector3.LEFT)
		valid = valid and is_equal_approx(model.rotation.y, -PI * 0.5)
		instance.set("action_lock", 9.0)
		instance.call("_on_character_model_animation_finished", &"spell4_winddown")
		valid = valid and is_zero_approx(float(instance.get("action_lock")))
		var voxel_shell := load("res://scripts/vfx/elastic_voxel_shell.gd")
		var landing_zap := load("res://assets/BinbunVFX_Vol2/ElectricFX/effects/zap/vfx_zap_lightning_01.tscn")
		valid = valid and voxel_shell != null and instance.has_method("_attach_e_voxel_shell")
		valid = valid and landing_zap != null and instance.has_method("_play_r_landing_zap")
		valid = valid and instance.has_method("_update_q_travel_deform")
		if database != null:
			valid = valid and int(database.get_rule(&"ryze.e.voxel_count", 0)) == 16
			valid = valid and is_equal_approx(float(database.get_rule(&"ryze.supercharge.duration", 0.0)), 2.5)
			valid = valid and is_equal_approx(float(database.get_rule(&"ryze.cast.speed_scale", 0.0)), 1.35)
			valid = valid and is_equal_approx(float(database.get_rule(&"ryze.cast.min_lock_seconds", 0.0)), 0.90)
			valid = valid and is_equal_approx(float(database.get_rule(&"ryze.supercharge.cast_speed_scale", 0.0)), 1.8)
			valid = valid and is_equal_approx(float(database.get_rule(&"ryze.supercharge.min_lock_seconds", 0.0)), 0.70)
			valid = valid and is_equal_approx(float(database.get_rule(&"ryze.t.spill_damage_ratio", 0.0)), 0.5)
			valid = valid and int(database.get_rule(&"ryze.t.grant_supercharge", 0)) == 1
			valid = valid and is_equal_approx(float(database.get_rule(&"ryze.e.launch_y_bias", 0.0)), 0.8)
			valid = valid and is_equal_approx(float(database.get_rule(&"ryze.hit.fallback_height", 0.0)), 1.15)
			valid = valid and is_equal_approx(float(database.get_rule(&"ryze.impact.contact_y_bias", -1.0)), 0.0)
			valid = valid and is_equal_approx(float(database.get_rule(&"ryze.e.bounce_ease", 0.0)), -2.2)
			valid = valid and int(database.get_rule(&"ryze.t.lightning_viewport_size", 0)) == 256
			valid = valid and is_equal_approx(float(database.get_rule(&"ryze.q.travel_stretch", 0.0)), 0.38)
			var flux := database.get_buff_modifier(&"ryze_flux", &"magic_resistance")
			valid = valid and flux != null and is_equal_approx(flux.value, 0.92)
		instance.queue_free()
	for script_path: String in [
		"res://scripts/characters/garen_actor.gd",
		"res://scripts/characters/target_dummy.gd",
		"res://scripts/characters/moving_training_dummy.gd",
		"res://scripts/characters/scuttle_crab.gd",
	]:
		var actor_script := load(script_path) as Script
		var actor: Node = actor_script.new() if actor_script != null else null
		valid = valid and actor != null and actor.has_method("apply_root") and actor.has_method("is_rooted") and actor.has_method("tick_root")
		if actor != null:
			actor.call("apply_root", 0.5)
			valid = valid and bool(actor.call("is_rooted"))
			actor.free()
	call_deferred(&"_check_archive_anchors", valid)


## W now binds the victim and cage in one emitter scene. R uses two metric
## anchors instead of the former winddown sprite's pixel-space transform.
func _check_archive_anchors(valid: bool) -> void:
	var host := Node3D.new()
	root.add_child(host)
	current_scene = host
	var actor := (load("res://scenes/units/ryze.tscn") as PackedScene).instantiate() as CharacterBody3D
	var victim := (load("res://scenes/units/target_dummy.tscn") as PackedScene).instantiate() as CharacterBody3D
	host.add_child(actor)
	host.add_child(victim)
	actor.position = Vector3(-2, 0, 1)
	victim.position = Vector3(1, 0, -1)
	var w := actor.call("_play_archive_w", victim, 0.3, 1.0) as Node3D
	var r := actor.call("_play_archive_r", actor.position, victim.position, 0.9) as Node3D
	var cage_ok: bool = w != null and w.get("runtime_target") == victim and w.get("_cage") != null
	cage_ok = cage_ok and is_equal_approx(w.get("root_time"), 1.0)
	cage_ok = cage_ok and w.get_node("Target").global_position.is_equal_approx(victim.position + Vector3.UP * 0.02)
	var warp_ok: bool = r != null and r.get_node("Start").global_position.is_equal_approx(actor.position + Vector3.UP * 0.02)
	warp_ok = warp_ok and r.get_node("End").global_position.is_equal_approx(victim.position + Vector3.UP * 0.02)
	warp_ok = warp_ok and r.get_node("End").global_basis.get_scale().is_equal_approx(Vector3.ONE)
	warp_ok = warp_ok and r.get_node("End").global_basis.y.is_equal_approx(actor.position.direction_to(victim.position))
	print("RYZE_ARCHIVE cage=%s warp=%s construction=%s" % [cage_ok, warp_ok, valid])
	host.queue_free()
	await process_frame
	quit(0 if valid and cage_ok and warp_ok else 1)
