extends Node3D

## Exploration owns movement and contact. Neither model is a combat actor.
## Input directions align with this camera's X/Z axes, independent of combat.
const WALK_SPEED := 5.35
const GUARD_CONTACT := 1.49
const EXIT_CONTACT := 1.04
const CHEST_CONTACT := 1.77

@onready var _flow: JourneyDirector = get_node("/root/GameFlow")
@onready var _party: CharacterBody3D = $Player
@onready var _visual: JourneyTraveler = $Player/Traveler
@onready var _guard: JourneyTraveler = $Guard
@onready var _camera: Camera3D = $Rig/Camera
@onready var _lid: MeshInstance3D = $Plaza/Landscape/Lid
@onready var _marks: Control = $HUD/Waymarks
@onready var _action: Button = $HUD/Destination
var _routes := PlazaRoutes.new()
var _path := PackedVector2Array()
var _facing := Vector2.RIGHT
var _armed := false
var _release := true
var _cutaway := {}
var _rival_name := ""
var _stride := 0.0


func _ready() -> void:
	var trip := _flow.trip
	var db := CombatData.database()
	if db == null or db.get_unit(trip.rival) == null:
		push_error("The gate trial requires a registered rival")
		process_mode = PROCESS_MODE_DISABLED
		return
	if not _routes.bake($Solids, ($Player/Body.shape as CylinderShape3D).radius):
		process_mode = PROCESS_MODE_DISABLED
		return
	_rival_name = db.get_unit(trip.rival).display_name
	_guard.present(trip.rival, Vector2(-1, .37))
	_guard.visible = not trip.defeated
	_party.position = trip.contact if trip.defeated else $Entrance.position
	_facing = trip.facing if trip.defeated else Vector2.RIGHT
	_visual.present(trip.leader, _facing)
	$Rig.position = _camera_anchor()
	$HUD/ExitAction.pressed.connect(_navigate.bind($Exit))
	_action.pressed.connect(_objective)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if _flow.changing or event.is_echo():
		return
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_ESCAPE:
				_navigate($Exit)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_objective()
			_:
				return
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var location: Node3D = _marks.point_at(event.position)
		if location != null:
			_navigate(location)
		else:
			var origin := _camera.project_ray_origin(event.position)
			var hit: Variant = Plane(Vector3.UP,0).intersects_ray(origin,_camera.project_ray_normal(event.position))
			if hit is Vector3:
				_walk_to(hit)
	else:
		return
	get_viewport().set_input_as_handled()


func _objective() -> void:
	if not _flow.trip.defeated:
		_navigate(_guard)
	elif not _flow.trip.chest_open:
		_navigate($Chest)
	else:
		_navigate($Exit)


func _navigate(site: Node3D) -> void:
	if _flow.changing:
		return
	var point := site.global_position
	if site == $Chest:
		point.z += 1.21
	_walk_to(point)


func _walk_to(point: Vector3) -> void:
	_path = _routes.route(_party.position,point)
	if not _path.is_empty():
		_marks.indicate(true,Vector3(_path[-1].x,0,_path[-1].y))


func _stop_walking() -> void:
	_path.clear()
	_marks.indicate(false)


## Clear the input held across a scene handoff. A fresh direction immediately
## cancels click-to-walk, with the same normalized diagonal speed.
func _intent(delta: float) -> Vector2:
	var input := Input.get_vector(&"battle_move_left", &"battle_move_right", &"battle_move_up", &"battle_move_down")
	input.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	input.y += float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	if _release:
		_release = not input.is_zero_approx()
		input = Vector2.ZERO
	if not input.is_zero_approx():
		_stop_walking()
		return input.limit_length()
	var current := Vector2(_party.position.x, _party.position.z)
	while not _path.is_empty():
		var diff := _path[0] - current
		if diff.length() > .058:
			return diff.limit_length(WALK_SPEED*delta) / (WALK_SPEED*delta)
		_path.remove_at(0)
		if _path.is_empty():
			_stop_walking()
	return Vector2.ZERO


func _physics_process(delta: float) -> void:
	if _flow.changing:
		return
	var input := _intent(delta)
	_party.velocity = Vector3(input.x,0,input.y)*WALK_SPEED
	_party.move_and_slide()
	_stride+=_party.get_position_delta().length()
	if _stride>=1.73:
		_stride-=1.73
		_flow.get_node("Sound").cue(&"step",.18)
	if not input.is_zero_approx():
		_facing = input.normalized()
	_visual.step(input,delta)
	_check_contacts()


## An encounter is edge-triggered. A loss starts at the safe marker and must
## produce a frame outside the trigger before a second contact can count.
func _check_contacts() -> void:
	var pos := _party.position
	if pos.distance_to($Exit.position) <= EXIT_CONTACT:
		_flow.leave_city()
		return
	var distance := pos.distance_to(_guard.position)
	if distance > GUARD_CONTACT:
		_armed = true
	elif _armed and not _flow.trip.defeated:
		_armed = false
		_stop_walking()
		_flow.meet_guard(pos,_facing)
		return
	if pos.distance_to($Chest.position) <= CHEST_CONTACT and _flow.trip.claim_seal():
		_stop_walking()
		_flow.get_node("Sound").cue(&"return")
		create_tween().tween_property(_lid,"rotation:x",-1.98,.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_refresh()


func _refresh() -> void:
	var trip := _flow.trip
	_marks.refresh(_rival_name, trip.defeated, trip.chest_open)
	if trip.chest_open:
		$HUD/Objective.text = "获得城徽 × 1　·　离开雄都，继续旅程"
		_action.caption = "前往出口"
	elif trip.defeated:
		$HUD/Objective.text = "试炼通过，靠近城门右侧的宝箱领取城徽。"
		_action.caption = "前往宝箱"
	elif not trip.report.is_empty():
		$HUD/Objective.text = "已回到安全点。再次靠近守卫即可重试。"
		_action.caption = "重新挑战"
	else:
		$HUD/Objective.text = "靠近广场守卫，开始一对一试炼。"
		_action.caption = "前往守卫"


func _camera_anchor() -> Vector3:
	return Vector3(clampf(_party.position.x*.63,-7.9,7.9),0,clampf(_party.position.z*.77,-4.67,5.17))


func _process(delta: float) -> void:
	$Rig.position = $Rig.position.lerp(_camera_anchor(),1.0-exp(-6.85*delta))
	var pos := _party.position
	for key: String in ["Inn", "Oak", "Market", "Fountain"]:
		var blocker := $Solids.get_node(key) as CollisionShape3D
		var mesh := $Plaza/Landscape.get_node(key) as MeshInstance3D
		var paint := mesh.material_override as ShaderMaterial
		var relative := pos - blocker.position
		var behind := relative.z < 0.0 and absf(relative.x) < (3.55 if key != "Fountain" else 2.0)
		_cutaway[key] = move_toward(float(_cutaway.get(key,0.0)),.97 if behind else 0.0,delta*6)
		paint.set_shader_parameter("reveal",_cutaway[key])
		paint.set_shader_parameter("traveler",pos+Vector3.UP)
