extends SceneTree

## Regression: Garen's E must release its cast lock and allow another skill after its authored duration.
func _initialize() -> void:
	var stage := load("res://DNF_Style_Prototype.tscn").instantiate() as Node3D
	root.add_child(stage)
	current_scene = stage
	await process_frame
	await process_frame
	var roster := stage.get_node("BattleHUD/HUDRoot/DebugDrawer/TrainingToolsPanel/VBox/Body/TrainingRosterPanel") as TrainingRosterPanel
	roster.set_training_units({&"friendly_dummy": false, &"enemy_dummy": false, &"scuttle": false})
	roster.set_roster(&"friendly", [&"garen"])
	roster.set_roster(&"enemy", [&"garen"])
	await process_frame
	await process_frame
	var characters := stage.get_node("Characters") as Node3D
	var garen := characters.get_node("Player") as CharacterBody3D
	var target := characters.get_node("RosterGarenRed") as CharacterBody3D
	garen.call("set_control_authority", 1)
	garen.global_position = Vector3.ZERO
	target.global_position = Vector3(1.0, 0.0, 0.0)
	target.set("max_health", 100000.0)
	target.set("current_health", 100000.0)
	garen.call("force_retarget_hostile")
	var skills := garen.get_node("SkillController")
	var cooldowns: Array = skills.get("cooldowns")
	for index in range(cooldowns.size()):
		cooldowns[index] = 999.0
	cooldowns[3] = 0.0
	cooldowns[1] = 0.0
	cooldowns[2] = 0.0
	cooldowns[4] = 0.0
	skills.call("set_target", target)
	var cast_started := bool(garen.call("execute_action", _player_skill(&"skill_e", &"e", target)))
	var ocean := skills.get_node("OceanStorm") as AnimatedSprite3D
	var breaker_request := _player_skill(&"skill_q", &"q", target)
	var q_available_during_spin := bool(garen.call("can_execute_action", breaker_request))
	var q_started_during_spin := q_available_during_spin and bool(garen.call("execute_action", breaker_request))
	var q_kept_spin_active := q_started_during_spin and bool(skills.get("is_casting")) \
		and int(skills.get("current_skill")) == 3
	var w_request := _player_skill(&"skill_w", &"w", target)
	var w_started_during_spin := bool(garen.call("execute_action", w_request)) \
		and bool(skills.get("is_casting")) and int(skills.get("current_skill")) == 3
	var early_recast_blocked := not bool(garen.call("can_execute_action", _player_skill(&"skill_e", &"e", target)))
	var waited := 0.0
	while float(skills.get("ocean_storm_loop_elapsed")) < 1.05 and waited < 1.5:
		await physics_frame
		waited += Engine.time_scale / float(Engine.physics_ticks_per_second)
	var recast_request := _player_skill(&"skill_e", &"e", target)
	var recast_available := bool(garen.call("can_execute_action", recast_request))
	var recast_ended := recast_available and bool(garen.call("execute_action", recast_request)) \
		and not bool(skills.get("is_casting")) and not ocean.visible and not ocean.is_playing()

	# Demacian Justice must interrupt an active spin and take ownership of the cast slot.
	cooldowns[3] = 0.0
	var second_spin_started := bool(garen.call("execute_action", _player_skill(&"skill_e", &"e", target)))
	var justice_request := _player_skill(&"skill_r", &"r", target)
	var justice_interrupts := bool(garen.call("can_execute_action", justice_request)) \
		and bool(garen.call("execute_action", justice_request)) and bool(skills.get("is_casting")) \
		and int(skills.get("current_skill")) == 4 and not ocean.visible and not ocean.is_playing()
	var justice_waited := 0.0
	while bool(skills.get("is_casting")) and justice_waited < 2.0:
		await physics_frame
		justice_waited += Engine.time_scale / float(Engine.physics_ticks_per_second)

	# A naturally completed spin must also release its lock for the next action.
	cooldowns[3] = 0.0
	cooldowns[1] = 0.0
	var final_spin_started := bool(garen.call("execute_action", _player_skill(&"skill_e", &"e", target)))
	var natural_waited := 0.0
	while bool(skills.get("is_casting")) and natural_waited < 4.5:
		await physics_frame
		natural_waited += Engine.time_scale / float(Engine.physics_ticks_per_second)
	await physics_frame
	var natural_end_released := final_spin_started and not bool(skills.get("is_casting")) \
		and int(skills.get("current_skill")) == 0 and not bool(skills.get("ocean_storm_loop_active")) \
		and not ocean.visible and not ocean.is_playing()
	# The opposing Garen can silence the player during the long test window; isolate E's action gate.
	skills.set("silence_timer", 0.0)
	var q_available_after_spin := bool(garen.call("can_execute_action", breaker_request))

	var valid := cast_started and q_kept_spin_active and w_started_during_spin and early_recast_blocked \
		and recast_ended and second_spin_started and justice_interrupts and natural_end_released \
		and q_available_after_spin
	print("GAREN_E_LIFECYCLE started=%s q_during=%s w_during=%s early_recast_blocked=%s recast_end=%s r_interrupt=%s natural_end=%s q_after=%s elapsed=%.2f anim=%s" % [
		cast_started, q_kept_spin_active, w_started_during_spin, early_recast_blocked,
		recast_ended, justice_interrupts, natural_end_released, q_available_after_spin,
		natural_waited, str(garen.get_node("GarenModel").get("current_animation")),
	])
	print("GAREN_E_POST state=%s player=%s dead=%s target_valid=%s q_cd=%.2f silence=%.2f" % [
		str(garen.get("state")), str(garen.call("is_player_controlled")), str(garen.get("is_dead")),
		str(garen.get("target") == target), float(cooldowns[1]), float(skills.get("silence_timer")),
	])
	await preload("res://tests/support/combat_teardown.gd").release(self, stage)
	quit(0 if valid else 1)


func _player_skill(action_id: StringName, skill_slot: StringName, target: CharacterBody3D) -> HeroActionRequest:
	var request := HeroActionRequest.new()
	request.source = HeroActionRequest.Source.PLAYER
	request.action_id = action_id
	request.skill_slot = skill_slot
	request.target = target
	return request
