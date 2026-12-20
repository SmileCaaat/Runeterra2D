extends SceneTree


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var packed := load("res://DNF_Style_Prototype.tscn") as PackedScene
	var passed := packed != null
	if packed == null:
		push_error("Training stage scene failed to load")
		quit(1)
		return

	var stage := packed.instantiate() as Node3D
	var authored_camera := stage.get_node("CameraRig/DNFCamera") as Camera3D
	var authored_camera_transform := authored_camera.transform
	var authored_fov := authored_camera.fov
	var valley := stage.get_node("World/Sunspire") as Node3D
	var authored_terrain := valley.transform
	passed = passed and authored_camera.has_node("CombatAudioListener")
	root.add_child(stage)
	current_scene = stage
	# SceneTree fixtures assign current_scene after _ready; bind the default roster
	# now, matching the main-scene startup path used by the game.
	(stage.get_node("BattleHUD") as BattleHUD).get_roster_panel().set_roster(&"friendly", [&"garen"])
	await process_frame
	passed = passed and stage.name == "TrainingGround"
	passed = passed and StringName(stage.get_meta(&"stage_profile_id", &"")) == &"open_training"
	passed = passed and StringName(stage.get_meta(&"stage_mode", &"")) == &"training"
	passed = passed and String(stage.get_meta(&"stage_display_name", "")) == "训练场"
	passed = passed and int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 1920
	passed = passed and int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 1080
	passed = passed and String(ProjectSettings.get_setting("display/window/stretch/aspect")) == "keep"
	var camera := stage.get_node("CameraRig/DNFCamera") as Camera3D
	passed = passed and camera.projection == Camera3D.PROJECTION_PERSPECTIVE
	passed = passed and camera.keep_aspect == Camera3D.KEEP_HEIGHT
	passed = passed and camera.transform.is_equal_approx(authored_camera_transform)
	passed = passed and is_equal_approx(camera.fov, authored_fov)
	passed = passed and camera.rotation_degrees.x > -30 and camera.rotation_degrees.x < -10
	passed = passed and absf(camera.rotation_degrees.y) > 10 and absf(camera.rotation_degrees.y) < 40

	var ground := stage.get_node("World/Ground/GroundMesh") as MeshInstance3D
	var deck := ground.mesh as BoxMesh
	var ground_material := ground.material_override as ShaderMaterial
	var collision := stage.get_node("World/Ground/GroundCollision") as CollisionShape3D
	passed = passed and deck != null and deck.size == Vector3(64, 0.5, 28)
	passed = passed and deck.size == (collision.shape as BoxShape3D).size
	passed = passed and ground.global_transform.is_equal_approx(collision.global_transform)
	passed = passed and is_zero_approx((ground.global_transform * ground.get_aabb()).end.y)
	passed = passed and ground_material.shader.resource_path.ends_with("terrace.gdshader")
	passed = passed and not stage.has_node("World/Backdrop")
	passed = passed and valley.transform.is_equal_approx(authored_terrain)
	passed = passed and valley.find_children("*", "CollisionObject3D").is_empty()
	for part in ["Highlands", "Aqueduct", "Terrace", "Gallery", "Gardens", "Watchposts"]:
		var model := valley.get_node(part) as MeshInstance3D
		passed = passed and model.mesh != null and model.mesh.get_surface_count() > 0
		passed = passed and model.material_override is ShaderMaterial
		passed = passed and model.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] != null
	var player_readability := stage.get_node("Characters/Player/UnitReadability")
	var player_model := stage.get_node("Characters/Player/GarenModel") as Node3D
	passed = passed and player_model != null
	passed = passed and not player_readability.has_node("MaskOutline")
	passed = passed and not player_readability.has_node("OutlineGlow")
	player_readability.call("refresh_team_visuals")
	var player_ring := player_readability.get_node_or_null("TeamGroundRing") as Sprite3D
	passed = passed and player_ring != null and player_ring.visible
	passed = passed and player_ring.modulate.b > player_ring.modulate.r

	var environment := (stage.get_node("Environment") as WorldEnvironment).environment
	var sun := stage.get_node("Sun") as DirectionalLight3D
	passed = passed and environment.fog_enabled and sun.shadow_enabled
	passed = passed and environment.ambient_light_energy > 0.0
	passed = passed and sun.visible
	passed = passed and sun.light_energy > 0.0

	passed = passed and is_equal_approx(stage.get_node("World/Architecture/BackWall").position.z, -14.0)
	passed = passed and is_equal_approx(stage.get_node("World/StageBounds/FrontLimit").position.z, 14.0)
	passed = passed and is_equal_approx(stage.get_node("World/Architecture/LeftWall").position.x, -32.0)
	passed = passed and is_equal_approx(stage.get_node("World/StageBounds/RightLimit").position.x, 32.0)
	# Only the deck and the four bounds can collide. Retired blockers must
	# stay absent even when runtime roster tools are in use.
	passed = passed and stage.get_node("World").find_children("*", "CollisionObject3D", true, false).size() == 5
	for retired in ["World/Architecture/RaisedPlatform", "World/Props", "World/Architecture/BackWall/BackWallMesh"]:
		passed = passed and not stage.has_node(retired)

	var battle_hud := stage.get_node_or_null("BattleHUD") as CanvasLayer
	passed = passed and battle_hud != null
	passed = passed and battle_hud.get_script() != null
	passed = passed and stage.get_node_or_null("TrainingRosterUI") == null
	if battle_hud != null:
		await process_frame
		await process_frame
		var bottom := battle_hud.get_node_or_null("HUDRoot/BottomHUD") as Control
		var debug := battle_hud.get_node_or_null("HUDRoot/DebugDrawer") as Control
		var combat_host := battle_hud.get_node_or_null("HUDRoot/CombatViewportContainer") as SubViewportContainer
		passed = passed and bottom != null and debug != null and combat_host != null
		passed = passed and is_equal_approx(bottom.anchor_top, 0.868)
		passed = passed and is_equal_approx(combat_host.anchor_bottom, 0.868)
		passed = passed and bottom.get_node_or_null("BottomBody/ABCColumns/TeamPanel") != null
		passed = passed and bottom.get_node_or_null("BottomBody/ABCColumns/CurrentHeroPanel") != null
		passed = passed and bottom.get_node_or_null("BottomBody/ABCColumns/EquipmentPanel") != null
		passed = passed and bottom.get_node_or_null("BottomBody/ABCColumns/CurrentHeroPanel/Margin/VBox/SelectedContent/SkillContainer/SkillFrameQ/SkillSlotQ") != null
		passed = passed and bottom.get_node_or_null("BottomBody/ABCColumns/EquipmentPanel/Margin/VBox/EquipContent/EquipCluster/EquipRow1/SpecialFrame/SpecialEquipmentSlot") != null
		passed = passed and bottom.get_node_or_null("BottomBody/ABCColumns/EquipmentPanel/Margin/VBox/EquipContent/EquipCluster/EquipRow1/EquipFrame1") != null
		passed = passed and bottom.get_node_or_null("BottomBody/ABCColumns/EquipmentPanel/Margin/VBox/EquipContent/AttrReserve") != null
		passed = passed and debug.get_node_or_null("CombatMetricsPanel") != null
		passed = passed and debug.get_node_or_null("TrainingToolsPanel") != null
		passed = passed and debug.get_node_or_null("AIDebugPanel") != null
		var roster_panel := debug.get_node_or_null("TrainingToolsPanel/VBox/Body/TrainingRosterPanel") as TrainingRosterPanel
		passed = passed and roster_panel != null
		if roster_panel != null:
			var controls := roster_panel.get("controls") as Dictionary
			passed = passed and controls.get("unit/friendly_dummy") is CheckBox
			passed = passed and controls.get("unit/enemy_dummy") is CheckBox
			passed = passed and controls.get("unit/scuttle") is CheckBox
			var team_slots: Array = battle_hud.get("_team_slots")
			var team_slot_row := bottom.get_node("BottomBody/ABCColumns/TeamPanel/Margin/VBox/HeroSlots") as HBoxContainer
			passed = passed and team_slots.size() == 1
			passed = passed and team_slot_row != null and team_slot_row.get_child_count() == 5
			if team_slots.size() == 1:
				var garen_avatar := team_slots[0].find_child("HeroAvatar", true, false) as TextureRect
				passed = passed and garen_avatar != null and garen_avatar.texture != null
				var garen_definition := CombatData.database().get_unit(&"garen")
				passed = passed and garen_avatar.texture.resource_path == CombatData.database().get_asset_profile(garen_definition.portrait_profile_id).resource_file
				passed = passed and team_slot_row.get_child(1).get_child_count() == 0
			var duo_roster: Array[StringName] = [&"garen", &"ryze"]
			roster_panel.call("set_roster", &"friendly", duo_roster)
			team_slots = battle_hud.get("_team_slots")
			passed = passed and team_slots.size() == 2
			passed = passed and team_slot_row.get_child_count() == 5
			passed = passed and team_slot_row.get_child(2).get_child_count() == 0
			if team_slots.size() == 2:
				var ryze_avatar := team_slots[1].find_child("HeroAvatar", true, false) as TextureRect
				passed = passed and ryze_avatar != null and ryze_avatar.texture != null
				var ryze_definition := CombatData.database().get_unit(&"ryze")
				passed = passed and ryze_avatar.texture.resource_path == CombatData.database().get_asset_profile(ryze_definition.portrait_profile_id).resource_file
				var ryze_key := InputEventKey.new()
				ryze_key.physical_keycode = KEY_F2
				ryze_key.pressed = true
				stage.get_node("BattleControlCoordinator").call("_unhandled_input", ryze_key)
				passed = passed and String((battle_hud.get("_name_label") as Label).text) == "瑞兹"
				passed = passed and not bool((battle_hud.get("_mp_fill") as ColorRect).get_parent().visible)
			var garen_roster: Array[StringName] = [&"garen"]
			roster_panel.call("set_roster", &"friendly", garen_roster)
			team_slots = battle_hud.get("_team_slots")
			passed = passed and team_slots.size() == 1
		var proxy := combat_host.get_node_or_null("CombatViewport/CombatCamera") as Camera3D
		passed = passed and proxy != null and proxy.current
		passed = passed and camera.current
		passed = passed and stage.get_viewport().disable_3d
		var combat_viewport := combat_host.get_node_or_null("CombatViewport") as SubViewport
		passed = passed and combat_viewport != null and not combat_viewport.audio_listener_enable_3d
		var listener := camera.get_node_or_null("CombatAudioListener") as AudioListener3D
		passed = passed and listener != null and listener.is_current()
		passed = passed and is_equal_approx((battle_hud as BattleHUD).get_combat_aspect(), (16.0 / 9.0) / 0.868)
		passed = passed and is_equal_approx((battle_hud as BattleHUD).get_hud_height_ratio(), 0.132)

		passed = passed and proxy.projection == camera.projection and is_equal_approx(proxy.fov, camera.fov)
		var framing_ok := _check_framing(stage, battle_hud, camera, proxy, ground_material)
		passed = passed and framing_ok
	print("TRAINING_STAGE open_training 64x28 perspective=true GLB=true passed=", passed)
	stage.queue_free()
	if not passed:
		push_error("Training stage visual verification failed")
	quit(0 if passed else 2)


## Freeze combat while checking the same world-space segment from different
## viewpoints, including an instantaneous switch between opposite corners.
func _check_framing(stage: Node3D, hud: BattleHUD, camera: Camera3D, proxy: Camera3D, paving: ShaderMaterial) -> bool:
	var duo: Array[StringName] = [&"garen", &"ryze"]
	hud.get_roster_panel().set_roster(&"friendly", duo)
	stage.get_node("Characters").process_mode = Node.PROCESS_MODE_DISABLED
	var garen := stage.get_node("Characters/Player") as CharacterBody3D
	var ryze := stage.get_node("Characters/RosterRyzeBlue") as CharacterBody3D
	var dummy := stage.get_node("Characters/EnemyTargetDummy1") as CharacterBody3D
	var options := hud.get_debug_drawer().get_node("AIDebugPanel/VBox/Body")
	var grid := options.get_node("MeterGrid") as CheckBox
	var labels := options.get_node("UnitLabels") as CheckBox
	var ring := stage.get_node("Markers/FocusRing") as MeshInstance3D
	var initial := camera.transform
	var initial_fov := camera.fov
	var angles := options.get_node("Angles")
	var ok := not proxy.get_cull_mask_value(20) and not bool(paving.get_shader_parameter("show_grid"))
	for actor in [garen, ryze]:
		ok = ok and actor.arena_max.is_equal_approx(Vector2(31.4, 13.4))
		ok = ok and actor.arena_min.is_equal_approx(-actor.arena_max)
	garen.position = Vector3(-31.4, 0, -13.4)
	ryze.position = Vector3(31.4, 0, 13.4)
	dummy.position = garen.position + Vector3(3, 0, 0)
	var end := garen.position + Vector3(5, 0, 0)
	for i in [0, 1, 0]:
		hud.select_hero(i)
		angles.get_node("Pitch").value = 32 if i == 1 else 12
		angles.get_node("Yaw").value = 40 if i == 1 else -40
		angles.get_node("Zoom").value = 120 if i == 1 else 80
		labels.button_pressed = i == 1
		grid.button_pressed = i == 1
		camera.h_offset = 0.05 * i
		camera.v_offset = -0.03 * i
		stage.call("_process", 1.0/60.0)
		hud.sync_combat_camera()
		ok = ok and proxy.transform.is_equal_approx(camera.global_transform)
		ok = ok and is_equal_approx(proxy.fov, camera.fov)
		ok = ok and (proxy.fov < initial_fov if i == 1 else proxy.fov > initial_fov)
		ok = ok and is_equal_approx(camera.rotation_degrees.y, angles.get_node("Yaw").value)
		ok = ok and proxy.h_offset == camera.h_offset and proxy.v_offset == camera.v_offset
		ok = ok and proxy.get_cull_mask_value(20) == labels.button_pressed
		ok = ok and proxy.get_cull_mask_value(19) != labels.button_pressed
		ok = ok and bool(paving.get_shader_parameter("show_grid")) == grid.button_pressed
		var focus := hud.get_selected_hero().global_position
		ok = ok and ring.visible and ring.global_position.is_equal_approx(focus + Vector3.UP * 0.04)
		ok = ok and proxy.is_position_in_frustum(focus) and proxy.is_position_in_frustum(focus + Vector3.UP * 2.5)
		ok = ok and CombatTargetQuery.first_hostile_on_segment(self, garen, garen.position, end, 0.3) == dummy
	options.get_node("Reset").pressed.emit()
	ok = ok and initial.is_equal_approx(camera.transform) and is_equal_approx(initial_fov, camera.fov)
	# A timer callback may move the selected hero between _process and draw.
	var before_warp := garen.position
	garen.position = Vector3(24, 0, 10)
	stage.call("_sync_late_movement")
	ok = ok and ring.global_position.is_equal_approx(garen.position + Vector3.UP * 0.04)
	ok = ok and proxy.transform.is_equal_approx(camera.global_transform)
	ok = ok and proxy.is_position_in_frustum(garen.position)
	garen.position = before_warp
	dummy.position.z += 1.0
	ok = ok and CombatTargetQuery.first_hostile_on_segment(self, garen, garen.position, end, 0.3) == null
	for x in [-31.4, 31.4]:
		for z in [-13.4, 13.4]:
			garen.position = Vector3(x, 0, z)
			stage.call("_process", 2.0)
			hud.sync_combat_camera()
			ok = ok and proxy.is_position_in_frustum(garen.position)
			ok = ok and proxy.is_position_in_frustum(garen.position + Vector3.UP * 2.5)
	var empty: Array[StringName] = []
	hud.get_roster_panel().set_roster(&"friendly", empty)
	stage.call("_process", 3.0)
	ok = ok and not ring.visible and stage.get_node("CameraRig").position.is_zero_approx()
	print("TRAINING_VIEW anchors/corners/selection/spatial queries=", ok)
	return ok
