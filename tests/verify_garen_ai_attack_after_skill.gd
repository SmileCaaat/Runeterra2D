extends SceneTree

## Regression: after a completed skill enters cooldown, Garen's AI must resume
## normal basic attacks while a valid target remains in melee range.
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
	garen.global_position = Vector3.ZERO
	target.global_position = Vector3(1.0, 0.0, 0.0)
	target.set("max_health", 100000.0)
	target.set("current_health", 100000.0)
	garen.call("force_retarget_hostile")
	var skills := garen.get_node("SkillController")
	var cooldowns: Array = skills.get("cooldowns")
	for index in range(1, cooldowns.size()):
		cooldowns[index] = 999.0
	cooldowns[3] = 0.0
	skills.call("set_target", target)
	var cast_started := bool(skills.call("begin_skill", 3, target))
	var waited := 0.0
	while bool(skills.get("is_casting")) and waited < 5.0:
		await physics_frame
		waited += Engine.time_scale / float(Engine.physics_ticks_per_second)
	var cast_finished := cast_started and not bool(skills.get("is_casting")) \
		and int(skills.get("current_skill")) == 0 and float(cooldowns[3]) > 0.0
	var attack_waited := 0.0
	while int(garen.get("combo_index")) < 0 and attack_waited < 2.0:
		await physics_frame
		attack_waited += Engine.time_scale / float(Engine.physics_ticks_per_second)
	var context: HeroAIContext = garen.call("_build_ai_context")
	var candidates: Array[HeroAIDecision] = garen.get("ai_brain").debug_top_candidates(8)
	var decision: HeroAIDecision = garen.get("ai_decision")
	var gate_ok := bool(garen.call("_can_execute_ai_decision", decision)) if decision != null else false
	var basic_available := false
	for candidate: HeroAIDecision in candidates:
		if candidate.action_id == &"basic_attack":
			basic_available = true
	var basic_started := int(garen.get("combo_index")) >= 0
	var valid: bool = cast_finished and basic_available and basic_started \
		and garen.get("target") == target and context.target_distance <= context.attack_range
	print("GAREN_AI_POST_SKILL cast=%s cooldown=%.2f target=%s distance=%.2f attack_range=%.2f top=%s decision=%s gate=%s state=%s consumed=%s generation=%s anim=%s combo=%d waited=%.2f" % [
		cast_finished, float(cooldowns[3]), str(garen.get("target") == target), context.target_distance,
		context.attack_range, _candidate_summary(candidates), str(decision.action_id if decision != null else "null"),
		gate_ok, str(garen.get("state")), str(garen.get("last_consumed_decision_generation")),
		str(garen.get("ai_brain").get("_generation")), str(garen.get_node("GarenModel").get("current_animation")),
		int(garen.get("combo_index")), attack_waited,
	])
	await preload("res://tests/support/combat_teardown.gd").release(self, stage)
	quit(0 if valid else 1)


func _candidate_summary(candidates: Array[HeroAIDecision]) -> String:
	var entries: Array[String] = []
	for candidate: HeroAIDecision in candidates:
		entries.append("%s:%.1f" % [candidate.action_id, candidate.score])
	return ",".join(entries)
