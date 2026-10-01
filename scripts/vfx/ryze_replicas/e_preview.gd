extends Node3D

## Ryze E: E_Cas, E_mis, E_tar, E_Debuff_Timer, E_Debuff_Break.
## Rules: shared/vfx/CONVERSION_RULES.md. E_Cas is Q_cas with E's values.
## Not drawn: attached meshes TATS / TATSFlash, E_mis distort, soft particles,
## orbital velocity on the Break sparks.
## Early-style bounce: the same E_mis hops caster → dummy 0 → 1 → 2.
## E_mis_bounce is not used. Each dummy keeps its own timer / break.
## A marked dummy hit again by E or an E bounce detonates Break immediately,
## then takes a fresh mark. Re-casting does not wipe live marks.
const TEX := "res://assets/vfx/ryze_replicas/textures/"
const MESH := "res://assets/vfx/ryze_replicas/meshes/"
const _ACTORS := preload("res://scripts/vfx/ryze_replicas/preview_actors.gd")

signal hit(index: int)
## Fired when a mark detonates (timeout or re-hit).
signal broken(index: int)

@onready var cast_point: Node3D = $Cast
@onready var missile: Node3D = $Missile
@onready var impact: Node3D = $Impact

var _cast: Array = []
var _mis: Array = []
var _tar: Array = []
## One timer + break group per dummy so three marks can sit at once.
var _feet: Array = []
var _timer: Array = []
var _break: Array = []
var _marked: Array = []
## Bumped to cancel a pending timeout Break when the mark detonates early.
var _mark_token: Array = []
var _token := 0

## Not in the particle bin: missile speed, and the debuff length (4 s in spell data).
## Bounce order is preview-only; hop time scales with distance so speed stays even.
@export var flight_time := 0.3
@export var debuff_time := 4.0
@export var height := 1.2
@export var start_pos := Vector3(0, 0, 3.2)
@export var bounce_order: Array[int] = [0, 1, 2]
var runtime_target: Node3D
var runtime_target_offset := Vector3.ZERO
## Runtime combat plays the authored break burst on impact without the long E debuff timer.
var runtime_instant_break := false


func _ready() -> void:
	_cast = [
		_add(_cast_glow()),
		_add(_cast_motes()),
		_add(_cast_wisps()),
	]
	_mis = [
		_add(_light()),
		_add(_outer_lightning()),
		_add(_center_dark()),
		_add(_center_glow()),
		_add_mesh(_runes_ring(false)),
		_add_mesh(_runes_ring(true)),
	]
	_tar = [
		_add(_flash()),
		_add(_flash_outer()),
		_add(_sparks()),
	]
	# Runtime E scenes follow one actual victim. Building the three preview dummies
	# here would allocate three complete timer/break emitter pools for every cast,
	# exhausting Godot's per-instance shader-uniform buffer during chain bounces.
	var target_count: int = 1 if is_instance_valid(runtime_target) else _ACTORS.DUMMY_POSITIONS.size()
	for i in target_count:
		var feet := Node3D.new()
		feet.name = "Feet%d" % i
		add_child(feet)
		_feet.append(feet)
		if runtime_instant_break:
			_timer.append([])
		else:
			_timer.append([
				_add_mesh(_swirl()),
				_add(_appear_sparks()),
				_add(_sparks_timer(false)),
				_add(_sparks_timer(true)),
				_add_mesh(_timer_runes(false)),
			])
		_break.append([
			_add_mesh(_room_shatters()),
			_add_mesh(_timer_runes(true)),
			_add(_break_sparks()),
		])
		_marked.append(false)
		_mark_token.append(0)


func _unhandled_input(event: InputEvent) -> void:
	if get_parent() != get_tree().root:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		play()
		get_viewport().set_input_as_handled()


func play() -> void:
	_token += 1
	var token := _token
	## Leave live marks alone so a re-cast can detonate them on hit.
	for node in _cast + _mis + _tar:
		node.kill()
	_fire_once(token)


func stop() -> void:
	_token += 1
	_clear_all_marks()
	for node in _cast + _mis + _tar:
		node.kill()


func _clear_all_marks() -> void:
	for i in _marked.size():
		_marked[i] = false
		_mark_token[i] = int(_mark_token[i]) + 1
		for node in _timer[i] + _break[i]:
			node.kill()


func _add(spec: Dictionary):
	var node := preload("res://scripts/vfx/ryze_replicas/lol_emitter.gd").new()
	node.name = str(spec["name"])
	add_child(node)
	node.configure(spec)
	return node


func _add_mesh(spec: Dictionary):
	var node := preload("res://scripts/vfx/ryze_replicas/lol_mesh_emitter.gd").new()
	node.name = str(spec["name"])
	add_child(node)
	node.configure(spec)
	return node


func _fire_once(token: int) -> void:
	var from := start_pos + Vector3(0, height, 0)
	if is_instance_valid(runtime_target):
		await _fire_runtime(token, from)
		return
	var first: Vector3 = _ACTORS.DUMMY_POSITIONS[bounce_order[0]] + Vector3(0, height, 0)
	var base_dist := from.distance_to(first)
	_place(cast_point, start_pos, first - from)
	for node in _cast:
		node.follow = cast_point
		node.begin()
	for hop in bounce_order.size():
		var index: int = bounce_order[hop]
		var target: Vector3 = _ACTORS.DUMMY_POSITIONS[index]
		var to := target + Vector3(0, height, 0)
		var hop_time := flight_time
		if base_dist > 0.001:
			hop_time = flight_time * from.distance_to(to) / base_dist
		_begin_mis(from, to)
		if not await _fly(token, from, to, hop_time):
			return
		_end_mis()
		_mark_dummy(token, index, from, to, target)
		from = to


func _fire_runtime(token: int, from: Vector3) -> void:
	var target := _runtime_target_position()
	var to := target + Vector3(0, height, 0)
	_place(cast_point, start_pos, to - from)
	for node in _cast:
		node.follow = cast_point
		node.begin()
	_begin_mis(from, to)
	if not await _fly_runtime(token, from):
		return
	_end_mis()
	target = _runtime_target_position()
	to = target + Vector3(0, height, 0)
	_mark_dummy(token, 0, from, to, target)


func _runtime_target_position() -> Vector3:
	return runtime_target.global_position + runtime_target_offset


func _fly_runtime(token: int, from: Vector3) -> bool:
	var elapsed := 0.0
	var duration := maxf(flight_time, 0.001)
	while elapsed < duration:
		if token != _token or not is_inside_tree() or not is_instance_valid(runtime_target):
			return false
		await get_tree().process_frame
		if token != _token or not is_inside_tree() or not is_instance_valid(runtime_target):
			return false
		elapsed += get_process_delta_time()
		var target := _runtime_target_position() + Vector3(0, height, 0)
		_place(missile, from.lerp(target, clampf(elapsed / duration, 0.0, 1.0)), target - from)
	return true


func _begin_mis(from: Vector3, to: Vector3) -> void:
	for node in _mis:
		node.kill()
	_place(missile, from, to - from)
	for node in _mis:
		node.follow = missile
		node.begin()


func _end_mis() -> void:
	for node in _mis:
		if str(node.spec.get("name", "")) in ["Light", "outer_lightning"]:
			node.stop_emit()
		else:
			node.kill()


## E_tar always plays. An existing mark detonates first; then a fresh timer starts.
func _mark_dummy(token: int, index: int, from: Vector3, to: Vector3, target: Vector3) -> void:
	_place(impact, to, from - to)
	_place(_feet[index], Vector3(target.x, 0.02, target.z), from - to)
	if runtime_instant_break:
		for node in _tar:
			node.follow = impact
			node.begin()
		for node in _break[index]:
			node.follow = _feet[index]
			node.begin()
		broken.emit(index)
		return
	if bool(_marked[index]):
		_detonate(index)
	for node in _tar:
		node.follow = impact
		node.begin()
	_start_mark(token, index)
	hit.emit(index)


func _start_mark(token: int, index: int) -> void:
	_marked[index] = true
	_mark_token[index] = int(_mark_token[index]) + 1
	var mark := int(_mark_token[index])
	for node in _timer[index]:
		node.follow = _feet[index]
		node.begin()
	await get_tree().create_timer(debuff_time).timeout
	if token != _token or mark != int(_mark_token[index]) or not is_inside_tree():
		return
	if bool(_marked[index]):
		_detonate(index)


func _detonate(index: int) -> void:
	if not bool(_marked[index]):
		return
	_marked[index] = false
	_mark_token[index] = int(_mark_token[index]) + 1
	for node in _timer[index]:
		node.kill()
	for node in _break[index]:
		node.follow = _feet[index]
		node.begin()
	broken.emit(index)


func _fly(token: int, from: Vector3, to: Vector3, duration: float) -> bool:
	var elapsed := 0.0
	while elapsed < duration:
		if token != _token or not is_inside_tree():
			return false
		await get_tree().process_frame
		if token != _token or not is_inside_tree():
			return false
		elapsed += get_process_delta_time()
		_place(missile, from.lerp(to, clampf(elapsed / duration, 0.0, 1.0)), to - from)
	return true


func _place(node: Node3D, pos: Vector3, dir: Vector3) -> void:
	var y := Vector3(dir.x, 0.0, dir.z).normalized()
	if y.length_squared() < 0.0001:
		y = Vector3.FORWARD
	var x := y.cross(Vector3.UP).normalized()
	var z := x.cross(y).normalized()
	node.global_transform = Transform3D(Basis(x, y, z), pos)


func _ck(times: Array, colors: Array) -> Array:
	var out: Array = []
	for i in times.size():
		out.append({"t": times[i], "c": colors[i]})
	return out


func _league(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, z, y)


# --- E_Cas (Q_cas layout; timeBeforeFirstEmission 1 dropped as in Q) ---

func _cast_glow() -> Dictionary:
	return {
		"name": "body_centerglow",
		"texture": TEX + "ryze_base_w_glow.png",
		"blend": 1, "orient": 0, "bound": true, "single": true, "burst": 1,
		"life": 2.5, "emitter_life": 0.1,
		"offset": _league(-20, 150, 0),
		"scale": Vector3(105, 120, 0), "rot_z": 90.0,
		"scale_keys": [Vector3(0, 1, 1), Vector3(1, 2.2, 2.2)],
		"birth_color": Color(0, 0.0627451, 0.47450984, 0.36862746),
		"color_keys": _ck([0.0, 0.1, 0.8], [
			Color(1, 1, 1, 0),
			Color(0.635294, 0.952941, 1, 1),
			Color(0.027451, 0.207843, 0.498039, 0),
		]),
		"pass": -12, "capacity": 2,
	}


func _cast_motes() -> Dictionary:
	return {
		"name": "MoteBurst",
		"texture": TEX + "ryze_base_z_brightspark.png",
		"blend": 4, "orient": 2, "bound": true, "local_vel": true,
		"rate": 3.0, "emitter_life": 1.6,
		"life": 0.5, "life_rand": Vector2(0.3, 3),
		"offset": _league(-20, 0, 20),
		"spawn": _league(30, 200, 30),
		"spawn_rand_min": _league(-1, 0.54, -1),
		"spawn_rand_max": _league(1, 1, 1),
		"vel": _league(0, 200, -100),
		"drag": 2.0,
		"scale": Vector3(30, 30, 0),
		"scale_keys": [
			Vector3(0, 0, 0),
			Vector3(0.1, 0.4, 0.4),
			Vector3(0.3, 0.8, 0.8),
			Vector3(0.4, 0.4, 0.4),
			Vector3(1, 0, 0),
		],
		"birth_color": Color(0.86666673, 0.9568628, 1, 1),
		"color_keys": _ck([0.0, 0.4, 1.0], [
			Color(0.607843, 0.843137, 1, 1),
			Color(0.592157, 0.878431, 1, 1),
			Color(0.784314, 0, 1, 0),
		]),
		"pass": 10, "capacity": 16,
	}


func _cast_wisps() -> Dictionary:
	return {
		"name": "Wisps",
		"texture": TEX + "ryze_base_r_telewarning_wisps.png",
		"tex_div": Vector2(2, 2), "frames": 4, "random_frame": true,
		"blend": 4, "orient": 1, "bound": true, "local_vel": true,
		"rate": 15.0, "emitter_life": 1.7,
		"life": 1.3, "life_rand": Vector2(0.745, 1.0),
		"offset": _league(-20, 0, 30),
		"spawn": _league(30, 170, 30),
		"spawn_rand_min": _league(-1, 0.5, -1),
		"spawn_rand_max": _league(1, 1, 1),
		"vel": _league(0, 200, -100),
		"drag": 2.0,
		# Bin tables flip the sign for half the particles (mirror); only the magnitude is kept.
		"scale": Vector3(10, 15, 1),
		"scale_rand_min": Vector3(0.5, 1, 1),
		"scale_rand_max": Vector3(1, 1, 1),
		"scale_keys": [Vector3(0, 0.2, 0.1), Vector3(0.3, 2, 1), Vector3(1, 0, 3)],
		"birth_color": Color(1, 1, 1, 0.29803923),
		"color_keys": _ck([0.0, 0.2, 0.5, 1.0], [
			Color(1, 1, 1, 0),
			Color(0, 0.701961, 1, 1),
			Color(0.376471, 0, 0.686275, 1),
			Color(0.007843, 0, 0.152941, 0),
		]),
		"pass": 1, "capacity": 48,
	}


# --- E_mis ---

## modulationFactor {0.5, 0.5, 2, 1} multiplied into birthColor.
func _light() -> Dictionary:
	return {
		"name": "Light",
		"texture": TEX + "common_flare-omnimax.png",
		"blend": 4, "orient": 0, "bound": true,
		"rate": 10.0, "life": 0.1, "emitter_life": 5.1, "emit_first": true,
		"scale": Vector3(100, 100, 0),
		"scale_keys": [Vector3(0, 0.5, 0.5), Vector3(1, 1.5, 1.5)],
		"birth_color": Color(0.5372549 * 0.5, 0.83921576 * 0.5, 2.0, 1),
		"color_keys": _ck([0.0, 0.25, 1.0], [
			Color(1, 1, 1, 0),
			Color(1, 1, 1, 1),
			Color(1, 1, 1, 0),
		]),
		"pass": 1, "capacity": 4,
	}


func _outer_lightning() -> Dictionary:
	return {
		"name": "outer_lightning",
		"texture": TEX + "ryze_base_p_aura_tex_blue.png",
		"tex_div": Vector2(2, 2), "frames": 4, "random_frame": true,
		"blend": 1, "orient": 0, "bound": true,
		"rate": 14.0, "emitter_life": 0.5, "emit_first": true,
		"life": 0.3, "life_rand": Vector2(0.5, 1.2),
		"scale": Vector3(90, 90, 0),
		"scale_keys": [Vector3(0, 0.45, 0.45), Vector3(1, 1, 1)],
		"color_keys": _ck([0.0, 0.1, 0.8, 1.0], [
			Color(1, 1, 1, 0),
			Color(0.152941, 1, 0.972549, 1),
			Color(0.003922, 0.05098, 0.654902, 1),
			Color(0, 0, 0.294118, 0),
		]),
		"pass": 7, "capacity": 12,
	}


func _center_dark() -> Dictionary:
	return {
		"name": "center_Dark",
		"texture": TEX + "ryze_base_q_mis_circle.png",
		"blend": 1, "orient": 1, "bound": true, "single": true, "burst": 1,
		"life": 0.6,
		"scale": Vector3(60, 60, 0),
		"birth_color": Color(0, 0, 0.12941177, 1),
		"pass": 0, "capacity": 1,
	}


func _center_glow() -> Dictionary:
	return {
		"name": "center_glow",
		"texture": TEX + "ryze_base_r_q_mis_center.png",
		"blend": 4, "orient": 1, "bound": true, "single": true, "burst": 1,
		"life": -1.0,
		"scale": Vector3(120, 120, 0),
		"birth_color": Color(0.6666667, 1, 1, 1),
		"color_keys": _ck([0.2, 0.5, 1.0], [
			Color(1, 1, 1, 1),
			Color(0.023529, 0.282353, 1, 1),
			Color(1, 1, 1, 0),
		]),
		"pass": 6, "capacity": 1,
	}


## ArbitraryQuad: a quad facing the flight, turning about the up axis.
## colorLookUp rampdown32 with x offset 0.38.
func _runes_ring(left: bool) -> Dictionary:
	return {
		"name": "RunesRing_left" if left else "RunesRing_right",
		"mesh": "quad",
		"texture": TEX + "ryze_base_w_mis_ring.png",
		"blend": 4, "bound": true, "single": true, "life": 1.0,
		"rot0": Vector3(0, 150, 0) if left else Vector3.ZERO,
		"rot_vel": Vector3(0, 100 if left else -100, 0),
		"rot_vel_rand_min": Vector3(1, 0.5, 1), "rot_vel_rand_max": Vector3(1, 1, 1),
		"scale": Vector3(100, 100, 40),
		"birth_color": Color(0.14902, 0.47451, 1, 1),
		"ramp_down": 0.33, "ramp_offset": 0.38,
		"pass": 0, "capacity": 1,
	}


# --- E_tar (FlexShape 0.005 factors are 1 on the dummy, see W) ---

func _flash() -> Dictionary:
	return {
		"name": "Flash",
		"texture": TEX + "ryze_base_e_flash.png",
		"blend": 4, "orient": 0, "bound": true, "single": true, "burst": 1,
		"life": 0.4,
		"scale": Vector3(70, 70, 0),
		"scale_keys": [Vector3(0, 1, 1), Vector3(1, 1.6, 1.6)],
		"birth_color": Color(0.19607845, 0.47058827, 1, 1),
		"color_keys": _ck([0.0, 0.5, 1.0], [
			Color(1, 1, 1, 1),
			Color(1, 1, 1, 1),
			Color(1, 1, 1, 0),
		]),
		"pass": 1, "capacity": 1,
	}


## colorLookUp rampdown32_03.
func _flash_outer() -> Dictionary:
	return {
		"name": "Flash_outer",
		"texture": TEX + "ryze_base_e_flash_2x2.png",
		"tex_div": Vector2(2, 2), "frames": 4, "random_frame": true,
		"blend": 4, "orient": 0, "single": true, "burst": 2,
		"life": 1.0, "life_rand": Vector2(0.2, 0.3),
		"scale": Vector3(40, 40, 0),
		"scale_rand_min": Vector3(0.9, 1, 1), "scale_rand_max": Vector3(1.2, 1.5, 1),
		"scale_keys": [Vector3(0, 0.65, 0.65), Vector3(1, 1.4, 1.6)],
		"birth_color": Color(0.6862745, 0.7843138, 1, 1),
		"color_keys": _ck([0.2, 0.5, 1.0], [
			Color(1, 1, 1, 1),
			Color(0.3, 0.2, 1, 1),
			Color(0.5, 0, 1, 1),
		]),
		"ramp_down": 0.2,
		"pass": 20, "capacity": 2,
	}


## birthDrag {3, 4, 3} as one scalar.
func _sparks() -> Dictionary:
	return {
		"name": "sparks",
		"texture": TEX + "ryze_base_shards.png",
		"tex_div": Vector2(2, 2), "frames": 4, "random_frame": true,
		"blend": 4, "orient": 1, "single": true, "burst": 10,
		"life": 0.7, "life_rand": Vector2(0.1, 1),
		"vel": _league(400, 100, -700),
		"vel_rand_min": _league(-1, -1, 0), "vel_rand_max": _league(1, 1, 1),
		"drag": 3.0,
		"scale": Vector3(15, 30, 0),
		"scale_rand_min": Vector3(1, 1, 1), "scale_rand_max": Vector3(3, 1, 1),
		"scale_keys": [Vector3(0, 1, 1), Vector3(1, 0, 1)],
		"color_keys": _ck([0.0, 0.1, 0.2, 1.0], [
			Color(0.152941, 1, 0.972549, 0),
			Color(0.513725, 0.831373, 1, 1),
			Color(0.364706, 0.756863, 1, 1),
			Color(0.203922, 0.003922, 1, 0),
		]),
		"pass": 1, "capacity": 10,
	}


# --- E_Debuff_Timer (on the dummy's feet) ---

## uvMode 2 and the birthUVOffset table are not read.
func _swirl() -> Dictionary:
	return {
		"name": "swirl",
		"mesh": MESH + "ryze_base_p_trundle_r_swirl.json",
		"texture": TEX + "ryze_base_p_trundle_r_swirl.png",
		"blend": 4, "bound": true,
		"rate": 2.0, "emitter_life": 2.0, "emit_first": true,
		"life": 2.0, "life_rand": Vector2(1, 2),
		"spawn": Vector3(0, 20, 0),
		"vel": Vector3(0, 10, 0),
		"vel_rand_min": Vector3(1, -2, 1), "vel_rand_max": Vector3(1, 2, 1),
		"rot0": Vector3(0, -90, 0),
		"rot_vel": Vector3(10, -200, 0),
		"rot_vel_rand_min": Vector3(-2, -2, 1), "rot_vel_rand_max": Vector3(2, 2, 1),
		"scale": Vector3(1, 3, 1),
		"scale_rand_min": Vector3(1, 0.5, 1), "scale_rand_max": Vector3(1, 1, 1),
		"scale_keys": [[0.0, Vector3(0.5, 1, 0.5)], [1.0, Vector3(1, 3, 1)]],
		"uv_scroll": Vector2(0.5, 0.5),
		"uv_scroll_rand_min": Vector2(0.5, 0), "uv_scroll_rand_max": Vector2(1, 0.1),
		"color_keys": _ck([0.0, 0.3, 1.0], [
			Color(1, 1, 1, 0),
			Color(1, 1, 1, 1),
			Color(1, 1, 1, 0),
		]),
		"pass": 3, "capacity": 6,
	}


func _ring_sparks(emitter_name: String) -> Dictionary:
	return {
		"name": emitter_name,
		"texture": TEX + "ryze_base_solar_tag.png",
		"blend": 4, "orient": 0, "bound": true, "uniform_scale": true,
		"spawn": _league(90, 0, 0),
		"spawn_rand_min": _league(0.95, 1, 1), "spawn_rand_max": _league(1.07, 1, 1),
		"scale": Vector3(70, 70, 0),
		"scale_rand_min": Vector3(0.3, 0.3, 1), "scale_rand_max": Vector3(1.5, 1.5, 1),
		"scale_keys": [Vector3(0, 1.6, 1.6), Vector3(0.8, 0, 0)],
		"color_keys": _ck([0.0, 0.2, 0.5, 1.0], [
			Color(0.431373, 0.831373, 1, 0),
			Color(0.431373, 0.831373, 1, 1),
			Color(0.431373, 0.831373, 1, 1),
			Color(0.431373, 0.831373, 1, 0),
		]),
		"pass": 10,
	}


func _appear_sparks() -> Dictionary:
	var spec := _ring_sparks("AppearSparks")
	spec.merge({
		"single": true, "burst": 125,
		"life": 0.5, "life_rand": Vector2(0.25, 1.5),
		"ring_angle": Vector2(100, 435),
		"capacity": 125,
	}, true)
	return spec


## The timer hand: emitRotationAngles animate 100 -> 435 degrees over the 3.95 s emitter life.
## Not negated like other ring angles: negated, the hand runs against timer_Runes' erase edge.
func _sparks_timer(second: bool) -> Dictionary:
	var spec := _ring_sparks("SparksTimer_2" if second else "SparksTimer_1")
	spec.merge({
		"rate": 25.0 if second else 15.0, "emitter_life": 3.95, "emit_first": true,
		"life": 0.5, "life_rand": Vector2(0.25, 1) if second else Vector2(0.5, 1),
		"ring_sweep": Vector2(100, 435),
		"scale_rand_max": Vector3(1, 1, 1),
		"capacity": 24 if second else 16,
	}, true)
	if not second:
		spec.merge({
			"blend": 1,
			"scale": Vector3(84, 84, 0),
			"scale_keys": [Vector3(0, 1, 1), Vector3(0.8, 0, 0)],
			"color_keys": _ck([0.0, 0.5, 1.0], [
				Color(0.431373, 0.831373, 1, 1),
				Color(0.431373, 0.831373, 1, 1),
				Color(0, 0, 0, 1),
			]),
			"pass": 0,
		}, true)
	return spec


## e_timer_mesh is a flat ring about 5 units wide; birthScale 23 makes it ~1.2 m.
## textureMult scrolls the mult mask off the runes: that is the countdown.
## whole = Break's Rune_Ring_Whole, a short flash of the same ring rising.
func _timer_runes(whole: bool) -> Dictionary:
	var spec := {
		"name": "Rune_Ring_Whole" if whole else "timer_Runes",
		"mesh": MESH + "ryze_base_e_timer_mesh.json",
		"texture": TEX + "ryze_base_e_timer_ring_runes.png",
		"mult_texture": TEX + "ryze_base_e_timer_ring_runes_mult.png",
		"mult_scroll": Vector2(0.115, 0),
		"blend": 5, "bound": true, "single": true,
		"spawn": Vector3(0, 5, 0),
		"rot0": Vector3(90, 0, 180),
		"scale": Vector3(23, 23, 0),
		"pass": 0,
	}
	if whole:
		spec.merge({
			"burst": 2, "life": 0.1,
			"vel": Vector3(0, 100, 0),
			"scale_keys": [[0.0, Vector3.ONE], [1.0, Vector3.ONE * 1.3]],
			"birth_color": Color(0.45882356, 0.45882356, 0.45882356, 0.57254905),
			"color_keys": _ck([0.0, 1.0], [Color(1, 1, 1, 1), Color(0, 0, 0, 0)]),
			"capacity": 2,
		}, true)
	else:
		spec.merge({
			"life": 4.7,
			"scale_keys": [
				[0.0, Vector3.ZERO],
				[0.00934, Vector3.ONE * 1.0278689],
				[0.019906, Vector3.ONE * 0.9704918],
				[0.03, Vector3.ONE],
			],
			"birth_color": Color(0.92549026, 0.92549026, 0.92549026, 1),
			"color_keys": _ck([0.75, 1.0], [Color(1, 1, 1, 1), Color(0, 0, 0, 0)]),
			"capacity": 1,
		}, true)
	return spec


# --- E_Debuff_Break ---

## ArbitraryQuad rune shards tumbling out of the ring. birthOrbitalVelocity not drawn.
func _room_shatters() -> Dictionary:
	return {
		"name": "Room_Shatters",
		"mesh": "quad",
		"texture": TEX + "ryze_base_e_break_runes_smoke_v2.png",
		"tex_div": Vector2(3, 2), "frames": 6, "random_frame": true,
		"blend": 0, "bound": true, "single": true, "burst": 15,
		"life": 0.15, "life_rand": Vector2(0.5, 3),
		"spawn": Vector3(80, 30, 30),
		"spawn_rand_min": Vector3(1, 1, 0.75), "spawn_rand_max": Vector3(1, 1, 1),
		"ring_angle": Vector2(-360, 360),
		"vel": Vector3(180, 0, 0),
		"drag": Vector3(3, 0, 3),
		"rot0": Vector3(90, 1, 1),
		"rot0_rand_min": Vector3(-90, 0, 1), "rot0_rand_max": Vector3(90, 90, 1),
		"rot_vel": Vector3(50, 100, 3),
		"rot_vel_rand_min": Vector3(-1, 0.15, -1), "rot_vel_rand_max": Vector3(1, 1, 1),
		"scale": Vector3(45, 45, 45),
		"scale_rand_min": Vector3(0.8, 0.8, 1), "scale_rand_max": Vector3(1, 1, 1),
		"scale_keys": [[0.0, Vector3.ONE], [1.0, Vector3.ONE * 1.5]],
		"uv_scroll": Vector2(0.25, 0),
		"color_keys": _ck([0.0, 1.0], [
			Color(0.109804, 0.792157, 1, 1),
			Color(0.654902, 0.039216, 0.898039, 0),
		]),
		"pass": 0, "capacity": 15,
	}


## birthDrag {7, 0, 7} as one scalar; birthOrbitalVelocity not drawn.
func _break_sparks() -> Dictionary:
	var spec := _ring_sparks("Sparks")
	spec.merge({
		"local_vel": true, "single": true, "burst": 40,
		"life": 0.2, "life_rand": Vector2(0.25, 2),
		"ring_angle": Vector2(100, 435),
		"vel": _league(600, 20, 0),
		"vel_rand_min": _league(0.6, 1, 1), "vel_rand_max": _league(1.1, 1, 1),
		"drag": 7.0,
		"birth_color": Color(1, 1, 1, 0.8078432),
		"color_keys": _ck([0.0, 0.2, 0.5, 1.0], [
			Color(1, 1, 1, 0),
			Color(0.811765, 0.898039, 1, 1),
			Color(0.85098, 0.54902, 1, 1),
			Color(0.556863, 0.011765, 1, 0),
		]),
		"capacity": 40,
	}, true)
	return spec
