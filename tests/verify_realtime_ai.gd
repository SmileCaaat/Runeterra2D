extends SceneTree

const Mage = preload("res://scripts/characters/ryze_actor.gd")
const Fighter = preload("res://scripts/characters/garen_actor.gd")
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	change_scene_to_file("res://DNF_Style_Prototype.tscn")
	await scene_changed
	var roster := current_scene.get_node("BattleHUD").get_roster_panel() as TrainingRosterPanel
	roster.set_training_units({&"friendly_dummy": false, &"enemy_dummy": false, &"scuttle": false})
	roster.set_roster(&"friendly", [&"garen", &"ryze"])
	roster.set_roster(&"enemy", [&"garen", &"ryze"])
	var actors := current_scene.get_node("Characters")
	var mage := actors.get_node("RosterRyzeBlue") as Mage
	var fighter := actors.get_node("Player") as Fighter
	var near := actors.get_node("RosterGarenRed") as Fighter
	var far := actors.get_node("RosterRyzeRed") as Mage
	for actor: Node in [mage, fighter, near, far]:
		actor.set_physics_process(false)
	mage.global_position = Vector3.ZERO
	fighter.global_position = Vector3.ZERO
	far.global_position = Vector3(12, 0, 0)
	near.global_position = Vector3(0.9, 0, 0)
	mage.target = far
	fighter.target = far
	mage.action_lock = 0.25
	fighter.state = Fighter.CombatState.ATTACK
	_check_targets(mage, fighter, far, "mid-action lock")
	mage.action_lock = 0.0
	fighter.state = Fighter.CombatState.CHASE
	mage.set_control_authority(HeroInstance.ControlAuthority.PLAYER)
	fighter.set_control_authority(HeroInstance.ControlAuthority.PLAYER)
	_check_targets(mage, fighter, far, "manual lock")
	mage.set_control_authority(HeroInstance.ControlAuthority.AI)
	fighter.set_control_authority(HeroInstance.ControlAuthority.AI)
	_check_targets(mage, fighter, near, "reachable threat")
	far.global_position = Vector3(0, 0, 0.8)
	_check_targets(mage, fighter, near, "no oscillation")
	far.global_position = Vector3(12, 0, 0)
	fighter.global_position = Vector3(-5, 0, 0)
	mage.target = near
	near.global_position = Vector3(3.875, 0, 0)
	for key: StringName in mage.cooldowns:
		mage.cooldowns[key] = 60.0
	var ctx := mage._build_ai_context()
	var filler := mage.ai_brain.think(ctx)
	_check(filler.action_id == &"basic_attack" and mage._can_execute_ai_decision(filler), "legal filler beats hold")
	# Give spacing two decisions to work. If the pursuer matches the full
	# retreat speed, an available attack is preferable to retreating forever.
	ctx.target_distance = 1.2
	ctx.target_position = Vector3.RIGHT * ctx.target_distance
	ctx.target_closing_speed = ctx.move_speed
	ctx.current_intent = &"retreat"
	ctx.current_intent_age = ctx.archetype.decision_interval * 2.0
	ctx.q_ready = true
	mage.ai_brain.clear_intent()
	_check(mage.ai_brain.think(ctx).action_id == &"skill_q", "fight back against sustained pursuit")
	ctx.target_closing_speed = ctx.move_speed * 0.5
	mage.ai_brain.clear_intent()
	_check(mage.ai_brain.think(ctx).action_id == &"retreat", "keep effective spacing")
	ctx = mage._build_ai_context()
	ctx.t_ready = true
	ctx.q_ready = true
	_check(not _has_awakening(ctx), "no single-spell opener")
	ctx.e_ready = true
	_check(_has_awakening(ctx), "burst window")
	ctx.target_distance = ctx.cast_range + 0.1
	_check(not _has_awakening(ctx), "no out-of-range burst")
	ctx.target_distance = ctx.preferred_distance
	ctx.e_ready = false
	ctx.extras[&"arcane_stacks"] = ctx.database.get_rule(&"ryze.t.ready_stack_count")
	_check(_has_awakening(ctx), "stack window")
	ctx.extras[&"arcane_stacks"] = 0
	ctx.extras[&"supercharged"] = true
	_check(_has_awakening(ctx), "supercharge window")
	mage.global_position = Vector3(mage.arena_max.x, 0, 0)
	near.global_position = mage.global_position - Vector3.RIGHT
	far.global_position = mage.global_position + Vector3.BACK * 1.5
	mage.ai_brain.clear_intent()
	var spacing := mage.ai_brain.think(mage._build_ai_context())
	_check(spacing.action_id == &"retreat" and spacing.has_destination
			and spacing.destination.z < 0.0 and spacing.destination.x <= mage.arena_max.x,
			"blocked retreat uses open flank")
	mage._execute_ai_decision(spacing)
	_check(mage.velocity.z < 0.0 and mage.global_position.x <= mage.arena_max.x, "side step executes")
	mage.global_position = Vector3(mage.arena_max.x, 0, mage.arena_max.y)
	near.global_position = mage.global_position - Vector3(0.7, 0, 0.7)
	far.global_position = Vector3(12, 0, 0)
	mage.ai_brain.clear_intent()
	var corner := mage.ai_brain.think(mage._build_ai_context())
	_check(corner.action_id == &"basic_attack", "trapped mage fights")
	mage.global_position = Vector3.ZERO
	near.global_position = Vector3(3.875, 0, 0)
	mage.silence_timer = 2.0
	mage._invalidate_ai_decision()
	mage._physics_process(1.0 / 60.0)
	_check(mage.action_lock > 0.0 and mage.last_consumed_decision_generation > 0, "silenced basic uses gate")
	print("REALTIME_AI failures=", failures)
	await preload("res://tests/support/combat_teardown.gd").release(self, current_scene)
	quit(0 if failures.is_empty() else 2)


func _has_awakening(ctx: HeroAIContext) -> bool:
	var options: Array[HeroAIDecision] = []
	RyzeAIKit.new().build_candidates(ctx, options)
	return options.any(func(option: HeroAIDecision) -> bool: return option.action_id == &"skill_t")


func _check_targets(mage: Mage, fighter: Fighter, expected: CharacterBody3D, label: String) -> void:
	mage._refresh_target()
	fighter._refresh_target()
	_check(mage.target == expected and fighter.target == expected, label)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
