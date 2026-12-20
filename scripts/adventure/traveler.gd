class_name JourneyTraveler
extends Node3D

## Visual rig, not a combatant. No hitboxes, AI, mana, target groups or attack callbacks.
var hero_id: StringName
var _running := false
var _model: Node3D


## Point the full 3D model down the road. The battle animator's side-view
## yaw limit is for combat and does not apply to town movement.
func present(id: StringName, direction: Vector2) -> void:
	if id not in Expedition.LEADERS:
		push_error("Missing traveling model for %s" % id)
		return
	hero_id = id
	_model = $Garen if id == &"garen" else $Ryze
	for rig: Node3D in [$Garen, $Ryze]:
		rig.visible = rig == _model
		rig.process_mode = PROCESS_MODE_INHERIT if rig.visible else PROCESS_MODE_DISABLED
	_running = false
	_model.rotation.y = atan2(direction.x, direction.y)
	_model.call(&"play_semantic", _idle(), 0.0)


## Input is in world X/Z. Ease the mesh into a turn without delaying translation.
func step(direction: Vector2, delta: float) -> void:
	var moving := not direction.is_zero_approx()
	if moving:
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(direction.x, direction.y), 1.0 - exp(-20.0 * delta))
	if moving != _running:
		_running = moving
		_model.call(&"play_semantic", &"run" if moving else _idle())


func _idle() -> StringName:
	return &"idle1" if hero_id == &"garen" else &"idle"
