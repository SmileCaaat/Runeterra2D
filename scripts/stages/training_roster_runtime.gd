extends Node

## Owns training participants independently of the selector. Red and blue
## actors always use clean PackedScenes, never a copy of a live animation or cast.
const GAREN_SCENE := preload("res://scenes/units/garen.tscn")
const RYZE_SCENE := preload("res://scenes/units/ryze.tscn")


## Team and spawn must be known before _ready queries targets and builds visuals.
func apply_roster(team: StringName, heroes: Array[StringName]) -> void:
	var characters := get_node("../Characters") as Node3D
	var ryze_name := "RosterRyzeBlue" if team == &"friendly" else "RosterRyzeRed"
	var existing := characters.get_node_or_null(ryze_name) as Node3D
	if heroes.has(&"ryze"):
		if existing == null:
			existing = RYZE_SCENE.instantiate() as Node3D
			existing.name = ryze_name
			existing.set("team", String(team))
			existing.set("enabled", true)
			existing.position = Vector3(-5.5, 0.0, -1.9) if team == &"friendly" else Vector3(5.5, 0.0, 1.9)
			characters.add_child(existing)
		else:
			existing.call("revive_for_training")
		existing.global_position = Vector3(-5.5, 0.0, -1.9) if team == &"friendly" else Vector3(5.5, 0.0, 1.9)
		if existing.has_method("_configure_team_groups"):
			existing.call("_configure_team_groups")
	elif existing != null:
		existing.queue_free()
	if team == &"friendly":
		var player := characters.get_node_or_null("Player") as Node3D
		if player != null:
			_set_combatant_active(player, heroes.has(&"garen"))
			if heroes.has(&"garen") and player.has_method("_configure_team_groups"):
				player.set("team", "friendly")
				player.call("_configure_team_groups")
	else:
		var red_garen := characters.get_node_or_null("RosterGarenRed") as CharacterBody3D
		if heroes.has(&"garen"):
			if red_garen == null:
				red_garen = GAREN_SCENE.instantiate() as CharacterBody3D
				red_garen.name = "RosterGarenRed"
				red_garen.set("team", "enemy")
				red_garen.position = Vector3(5.5, 0.0, -1.9)
				characters.add_child(red_garen)
			else:
				red_garen.global_position = Vector3(5.5, 0.0, -1.9)
				_set_combatant_active(red_garen, true)
		elif red_garen != null:
			red_garen.queue_free()
	_retarget_roster_combatants(characters)


## Neutral targets and dummies only exist on the training stage.
func apply_training_units(training_units: Dictionary) -> void:
	var characters := get_node("../Characters") as Node3D
	_set_training_targets_active(characters, [&"FriendlyTargetDummy1", &"FriendlyTargetDummy2"], bool(training_units[&"friendly_dummy"]))
	_set_training_targets_active(characters, [&"EnemyTargetDummy1", &"EnemyTargetDummy2"], bool(training_units[&"enemy_dummy"]))
	var scuttle_spawner := characters.get_node_or_null("ScuttleCrabSpawner")
	if scuttle_spawner != null and scuttle_spawner.has_method("set_training_enabled"):
		scuttle_spawner.call("set_training_enabled", bool(training_units[&"scuttle"]))
	_retarget_roster_combatants(characters)


func _set_training_targets_active(characters: Node3D, target_names: Array[StringName], active: bool) -> void:
	for target_name: StringName in target_names:
		var target := characters.get_node_or_null(NodePath(target_name)) as Node3D
		if target == null:
			continue
		if active and bool(target.get("is_dead")) and target.has_method("_respawn"):
			target.call("_respawn")
		_set_combatant_active(target, active)


func _retarget_roster_combatants(characters: Node3D) -> void:
	for child: Node in characters.get_children():
		if child.has_method("force_retarget_hostile"):
			child.call("force_retarget_hostile")


func _set_combatant_active(combatant: Node3D, active: bool) -> void:
	combatant.visible = active
	combatant.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	if active and combatant.has_method("revive_for_training"):
		combatant.call("revive_for_training")
	elif active:
		if not combatant.is_in_group(&"combat_target"):
			combatant.add_to_group(&"combat_target")
		if combatant.has_method("_configure_team_groups"):
			combatant.call("_configure_team_groups")
	elif combatant.is_in_group(&"combat_target"):
		combatant.remove_from_group(&"combat_target")
	var skill_controller := combatant.get_node_or_null("SkillController")
	if skill_controller != null:
		if not active:
			skill_controller.set("is_casting", false)
	for child: Node in _all_descendants(combatant):
		if child is AudioStreamPlayer or child is AudioStreamPlayer3D:
			(child as Node).call("stop")
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred("disabled", not active)


func _all_descendants(node: Node) -> Array[Node]:
	var result: Array[Node] = []
	for child: Node in node.get_children():
		result.append(child)
		result.append_array(_all_descendants(child))
	return result
