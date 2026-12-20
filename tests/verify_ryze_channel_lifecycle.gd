extends SceneTree

const Mage = preload("res://scripts/characters/ryze_actor.gd")
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


## Sample every physics tick, including when two ticks precede one render frame.
## No action may start between channel completion and the landing/buff callback.
func _run() -> void:
	change_scene_to_file("res://DNF_Style_Prototype.tscn")
	await scene_changed
	var roster := current_scene.get_node("BattleHUD").get_roster_panel() as TrainingRosterPanel
	roster.set_training_units({&"friendly_dummy": false, &"enemy_dummy": false, &"scuttle": false})
	roster.set_roster(&"friendly", [&"ryze"])
	roster.set_roster(&"enemy", [&"garen"])
	var mage := current_scene.get_node("Characters/RosterRyzeBlue") as Mage
	var enemy := current_scene.get_node("Characters/RosterGarenRed") as CharacterBody3D
	enemy.set_physics_process(false)
	enemy.global_position = Vector3(8.5, 0, 0)
	mage.global_position = Vector3.ZERO
	mage.force_retarget_hostile()
	var ctx := mage._build_ai_context()
	var walking := mage.ai_brain.think(ctx)
	_check(walking.action_id == &"approach", "walk to nearby stationary opponent")
	mage._invalidate_ai_decision()
	enemy.global_position = Vector3(12.0, 0, 0)
	var warp := mage.ai_brain.think(mage._build_ai_context())
	_check(warp.action_id == &"ryze_r_engage" and mage._try_consume_ai_one_shot(warp), "long-range entry")
	var slipped := false
	var landed := false
	var followup := false
	for tick in 120:
		await physics_frame
		if not landed:
			landed = mage.position.distance_to(warp.destination) < 0.01
			if not landed and (mage.action_lock <= 0.0 or mage.position.length() > 0.01):
				slipped = true
		if landed and mage.last_consumed_decision_generation > warp.generation:
			followup = true
			break
	_check(landed and not slipped and followup, "lock holds until landing then resumes")
	_check(mage.position.distance_to(warp.destination) < 0.01, "no stale approach after warp")
	# Retire the action and the target before probing channels without outside damage.
	mage._die()
	mage.revive_for_training()
	mage.set_control_authority(HeroInstance.ControlAuthority.PLAYER)
	enemy.global_position = Vector3(-25, 0, 0)
	mage.global_position = Vector3.ZERO
	_check(mage.request_player_skill(&"t"), "start T")
	var early_unlock := false
	for tick in 80:
		await physics_frame
		if mage.desperate_timer > 0.0:
			break
		if mage.action_lock <= 0.0:
			early_unlock = true
	_check(not early_unlock and mage._is_supercharged() and mage.action_lock <= 0.0, "buff before next action")
	mage._die()
	mage.revive_for_training()
	var normal_speed := float(mage.character_model.get("animation_speed_scale"))
	_check(mage.request_player_skill(&"r", Vector2.RIGHT), "start interruptible R")
	await create_timer(0.25).timeout
	mage._die()
	mage.revive_for_training()
	_check(is_equal_approx(float(mage.character_model.get("animation_speed_scale")), normal_speed), "restore speed on death")
	_check(mage.request_player_skill(&"t"), "start fresh T")
	await create_timer(0.2).timeout
	mage._die()
	mage.revive_for_training()
	await create_timer(1.0).timeout
	_check(mage.position.length() < 0.01 and mage.action_lock <= 0.0 and mage.arcane_stacks == 0,
			"cancel pending landing")
	_check(mage.desperate_timer == 0.0 and mage.supercharged_casts == 0 and mage.super_armor_timer == 0.0,
			"cancel pending buff")
	# Outgoing field nodes can outlive the arena for one process frame.
	# Reattaching the same controller must not revive a pending cast.
	mage.set_physics_process(false)
	var fired: Array[int] = []
	var controller := mage.skill_controller as RyzeSkillController
	controller.play_action_to_end(&"spell1", 0.3, func() -> void: fired.append(1))
	_check(is_inf(controller.action_lock) and fired.is_empty(), "pending windup before detaching")
	var owner_node := controller.get_parent()
	owner_node.remove_child(controller)
	owner_node.add_child(controller)
	var trail := mage.supercharge_mesh_afterimage as MeshAfterimage3D
	var parent := trail.get_parent()
	parent.remove_child(trail)
	trail.capture(mage.character_model)
	parent.add_child(trail)
	await create_timer(1.1).timeout
	_check(fired.is_empty() and controller.action_lock == 0.0, "no late hit after scene exit")
	print("RYZE_CHANNEL failures=", failures, " destination=", warp.destination)
	await preload("res://tests/support/combat_teardown.gd").release(self, current_scene)
	quit(0 if failures.is_empty() else 2)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
