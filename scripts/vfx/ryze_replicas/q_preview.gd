extends Node3D

## Ryze Q_cas, Q_Mis, and Q_tar, sprites plus SCB mesh emitters.
## Not drawn: attached meshes TATS / TATSFlash (body tattoo glow), distort.
## Same player as BA: 100 League units = 1 meter, full atlases.
## League Z-forward / Y-up offsets are stored as our Y-forward / Z-up.
const TEX := "res://assets/vfx/ryze_replicas/textures/"
const MESH := "res://assets/vfx/ryze_replicas/meshes/"

signal arrived

@onready var cast_point: Node3D = $Cast
@onready var missile: Node3D = $Missile
@onready var impact: Node3D = $Impact

var _cast: Array = []
var _mis: Array = []
var _tar: Array = []
var _token := 0

@export var flight_time := 0.3
@export var loop_delay := 0.45
@export var start_pos := Vector3(0, 1.2, 3.2)
@export var end_pos := Vector3(0, 1.2, -3.2)
var runtime_target: Node3D
var runtime_target_offset := Vector3.ZERO


func _ready() -> void:
	_cast = [
		_add(_cast_glow()),
		_add(_cast_motes()),
		_add(_cast_wisps()),
		_add_mesh(_mesh_spinring()),
	]
	_mis = [
		_add(_dark_glow()),
		_add(_leading_edge()),
		_add(_rune_trail()),
		_add(_light_trail()),
		_add(_whisps()),
		_add_mesh(_mesh_front_cone()),
		_add_mesh(_spinning_trail()),
	]
	_tar = [
		_add(_flash_dark()),
		_add(_flash_hit()),
		_add(_shards()),
		_add(_bright_flash()),
	]
	impact.position = end_pos


func _unhandled_input(event: InputEvent) -> void:
	if get_parent() != get_tree().root:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		play()
		get_viewport().set_input_as_handled()


func play() -> void:
	_token += 1
	var token := _token
	_stop_emitters()
	_fire_once(token)


func stop() -> void:
	_token += 1
	_stop_emitters()


## Ends the visual flight at the logical projectile's collision point.
func finish_at(hit_position: Vector3) -> void:
	_token += 1
	for node in _mis:
		var emitter_name := str(node.spec.get("name", ""))
		if emitter_name in ["rune_trail", "light_trail", "trailing_whisps", "spinning_trail"]:
			node.stop_emit()
		else:
			node.kill()
	end_pos = hit_position
	_place(impact, end_pos, Vector3.FORWARD)
	for node in _tar:
		node.follow = impact
		node.begin()
	arrived.emit()


func _stop_emitters() -> void:
	for node in _cast + _mis + _tar:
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
	_place(cast_point, Vector3(start_pos.x, 0.0, start_pos.z), end_pos - start_pos)
	_place(missile, start_pos, end_pos - start_pos)
	for node in _cast:
		node.follow = cast_point
		node.begin()
	for node in _mis:
		node.follow = missile
		node.begin()
	if not await _fly(token):
		return
	for node in _mis:
		var emitter_name := str(node.spec.get("name", ""))
		if emitter_name in ["rune_trail", "light_trail", "trailing_whisps", "spinning_trail"]:
			node.stop_emit()
		else:
			node.kill()
	end_pos = _current_end_pos()
	_place(impact, end_pos, Vector3.FORWARD)
	for node in _tar:
		node.follow = impact
		node.begin()
	arrived.emit()
	await get_tree().create_timer(0.45).timeout


func _fly(token: int) -> bool:
	var elapsed := 0.0
	while elapsed < flight_time:
		if token != _token or not is_inside_tree():
			return false
		await get_tree().process_frame
		if token != _token or not is_inside_tree():
			return false
		elapsed += get_process_delta_time()
		_move_missile(clampf(elapsed / flight_time, 0.0, 1.0))
	return true


func _move_missile(u: float) -> void:
	var target := _current_end_pos()
	_place(missile, start_pos.lerp(target, u), target - start_pos)


func _current_end_pos() -> Vector3:
	if is_instance_valid(runtime_target):
		return runtime_target.global_position + runtime_target_offset
	return end_pos


func _place(node: Node3D, pos: Vector3, dir: Vector3) -> void:
	var y := dir.normalized()
	if y.length_squared() < 0.0001:
		y = Vector3.FORWARD
	var x := y.cross(Vector3.UP)
	if x.length_squared() < 0.0001:
		x = Vector3.RIGHT
	x = x.normalized()
	var z := x.cross(y).normalized()
	node.global_transform = Transform3D(Basis(x, y, z), pos)


func _ck(times: Array, colors: Array) -> Array:
	var out: Array = []
	for i in times.size():
		out.append({"t": times[i], "c": colors[i]})
	return out


func _league(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, z, y)


func _cast_glow() -> Dictionary:
	return {
		"name": "body_centerglow",
		"texture": TEX + "ryze_base_w_glow.png",
		"blend": 1, "orient": 0, "bound": true, "single": true, "burst": 1,
		"life": 2.5, "emitter_life": 0.1,
		"offset": _league(-20, 150, 0),
		"scale": Vector3(105, 120, 0), "rot_z": 90.0,
		"scale_keys": [Vector3(0, 1, 1), Vector3(1, 2.2, 2.2)],
		"birth_color": Color(0, 0.0627451, 0.47450984, 0.32941177),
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
		"life": 0.5, "life_rand": Vector2(0.3, 2.2),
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
		"spawn": _league(30, 160, 30),
		"spawn_rand_min": _league(-1, 0.2, -1),
		"spawn_rand_max": _league(1, 1, 1),
		"vel": _league(0, 200, -100),
		"drag": 2.0,
		"scale": Vector3(10, 15, 1),
		"scale_rand_min": Vector3(0.5, 1, 1),
		"scale_rand_max": Vector3(2, 2, 1),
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


func _dark_glow() -> Dictionary:
	return {
		"name": "Dark_glow",
		"texture": TEX + "ryze_base_q_cirlcle_01.png",
		"blend": 1, "orient": 0, "bound": true, "single": true, "burst": 1,
		"life": 1.0, "emitter_life": 0.55,
		"offset": Vector3(0, -80, -20),
		"scale": Vector3(150, 200, 0),
		"birth_color": Color(0.102, 0.0, 0.169, 0.63),
		"pass": -1, "capacity": 2,
	}


func _leading_edge() -> Dictionary:
	return {
		"name": "missile",
		"texture": TEX + "ryze_base_q_leadingedge.png",
		"tex_div": Vector2(2, 2), "frames": 4, "random_frame": true,
		"blend": 4, "orient": 1, "bound": true,
		"rate": 30.0, "emitter_life": 1.0, "life": 0.15,
		"offset": Vector3(0, -40, 0),
		"scale": Vector3(130, 130, 8), "uv_flip_v": 1.0,
		"scale_keys": [Vector3(0, 1, 0), Vector3(0.3, 1, 1), Vector3(1, 1, 0.5)],
		"birth_color": Color(0.306, 0.620, 1, 1),
		"color_keys": _ck([0.0, 0.05, 0.999, 1.0], [
			Color(0, 1, 1, 0),
			Color(0.776, 0.847, 1, 1),
			Color(0.416, 0.816, 1, 1),
			Color(0, 0, 0.204, 0),
		]),
		"pass": 3, "capacity": 8,
	}


func _rune_trail() -> Dictionary:
	return {
		"name": "rune_trail",
		"texture": TEX + "ryze_base_q_mis_trail.png",
		"blend": 1, "orient": 1, "uv_swap": 1.0,
		"trail_step": 500.0, "emitter_life": 0.55, "life": 0.8,
		"offset": Vector3(0, -40, 0),
		"scale": Vector3(80, 500, 0),
		"alpha_ref": 52.0 / 255.0,
		"birth_color": Color.WHITE,
		"color_keys": _ck([0.0, 0.05, 0.3, 0.45, 1.0], [
			Color(0.329, 1, 1, 0),
			Color(0.153, 1, 0.973, 1),
			Color(0.384, 0.714, 1, 1),
			Color(0.102, 0.063, 0.494, 0.47),
			Color(0, 0, 0, 0),
		]),
		"pass": -1, "capacity": 4,
	}


func _light_trail() -> Dictionary:
	return {
		"name": "light_trail",
		"texture": TEX + "ryze_base_q_mis_trail_shape.png",
		"tex_div": Vector2(6, 1), "frames": 6, "random_frame": true,
		"blend": 1, "orient": 1, "uv_swap": 1.0,
		"trail_step": 1000.0, "emitter_life": 0.8, "life": 0.8,
		"offset": Vector3(0, -40, 0),
		"scale": Vector3(100, 100, 0),
		"birth_color": Color.WHITE,
		"color_keys": _ck([0.0, 0.1, 0.3, 1.0], [
			Color(0, 1, 1, 0),
			Color(0.361, 0.647, 1, 0.67),
			Color(0.043, 0.043, 1, 0.2),
			Color(0.020, 0.082, 0.349, 0),
		]),
		"pass": 1, "capacity": 12,
	}


func _whisps() -> Dictionary:
	return {
		"name": "trailing_whisps",
		"texture": TEX + "common_global_item_elixirofsorcery_glow.png",
		"tex_div": Vector2(2, 1), "frames": 2, "random_frame": true,
		"blend": 4, "orient": 0,
		"emit_delay": 0.1, "rate": 20.0, "emitter_life": 0.66,
		"life": 0.7, "life_rand": Vector2(0.5, 1.0),
		"vel": Vector3(10, 10, 175),
		"vel_rand_min": Vector3(-1, -1, 0.5),
		"vel_rand_max": Vector3(1, 1, 1),
		"drag": 0.8,
		"scale": Vector3(50, 50, 0),
		"scale_rand_min": Vector3(1, 1, 1),
		"scale_rand_max": Vector3(2, 2, 1),
		"scale_keys": [Vector3(0, 0.3, 0.3), Vector3(1, 1.1, 1.1)],
		"birth_color": Color(0.596, 0.690, 1, 0.22),
		"color_keys": _ck([0.0, 0.1, 0.3, 1.0], [
			Color(1, 1, 1, 0),
			Color(1, 1, 1, 1),
			Color(0.667, 0.667, 1, 1),
			Color(0.333, 0.333, 1, 0),
		]),
		"pass": 1, "capacity": 24,
	}


func _flash_dark() -> Dictionary:
	return {
		"name": "Flash_darkglow",
		"texture": TEX + "ryze_base_q_cirlcle_01.png",
		"blend": 1, "orient": 0, "single": true, "burst": 1,
		"life": 0.2, "scale": Vector3(70, 70, 0),
		"scale_keys": [Vector3(0, 0.5, 0.5), Vector3(1, 5, 5)],
		"birth_color": Color(0.15, 0.2, 0.45, 1),
		"color_keys": _ck([0.0, 0.35, 1.0], [
			Color(1, 1, 1, 1),
			Color(1, 1, 1, 1),
			Color(1, 1, 1, 0),
		]),
		"pass": 0, "capacity": 2,
	}


func _flash_hit() -> Dictionary:
	return {
		"name": "Flash_hit",
		"texture": TEX + "ryze_base_e_flash_2x2.png",
		"tex_div": Vector2(2, 2), "frames": 4,
		"blend": 1, "orient": 0, "single": true, "burst": 1,
		"life": 0.35,
		"scale": Vector3(80, 80, 0),
		"scale_rand_min": Vector3(0.9, 1.0, 1),
		"scale_rand_max": Vector3(1.2, 1.5, 1),
		"scale_keys": [Vector3(0, 0, 0), Vector3(0.05, 0.9, 1), Vector3(0.5, 1.1, 1.3)],
		"birth_color": Color.WHITE,
		"color_keys": _ck([0.0, 0.3, 0.5, 1.0], [
			Color(0.710, 0.827, 1, 1),
			Color(0.153, 1, 0.973, 1),
			Color(0.031, 0.204, 0.580, 1),
			Color(0.086, 0.122, 0.337, 0),
		]),
		"pass": 5, "capacity": 2,
	}


func _shards() -> Dictionary:
	return {
		"name": "shards",
		"texture": TEX + "ryze_base_shards.png",
		"tex_div": Vector2(2, 2), "frames": 4, "random_frame": true,
		"blend": 1, "orient": 1, "single": true, "burst": 10,
		"life": 0.5, "life_rand": Vector2(0.1, 1.0),
		"vel": Vector3(300, -400, 300),
		"vel_rand_min": Vector3(-1, 0.2, -1),
		"vel_rand_max": Vector3(1, 1, 1),
		"drag": 3.0,
		"scale": Vector3(40, 60, 0),
		"scale_rand_min": Vector3(1, 1, 1),
		"scale_rand_max": Vector3(3, 1, 1),
		"birth_color": Color.WHITE,
		"color_keys": _ck([0.0, 0.2, 0.7, 1.0], [
			Color(0.169, 0.529, 1, 1),
			Color(0.153, 1, 0.973, 1),
			Color(0.027, 0.027, 1, 0.58),
			Color(0.090, 0, 0.455, 0),
		]),
		"pass": 1, "capacity": 12,
	}


func _bright_flash() -> Dictionary:
	return {
		"name": "bright_flash",
		"texture": TEX + "common_flareblue.png",
		"blend": 4, "orient": 0, "single": true, "burst": 1,
		"life": 0.26, "scale": Vector3(180, 150, 0),
		"birth_color": Color(0.7, 0.9, 1, 1),
		"color_keys": _ck([0.0, 1.0], [Color(1, 1, 1, 1), Color(0.4, 0.7, 1, 0)]),
		"pass": 2, "capacity": 2,
	}


# --- SCB mesh emitters ---
# Spec vectors stay in League axis order (Y up); lol_mesh_emitter converts them.
# Hand-tuned on Q_Mis, like the sprites above: bin heights (front_cone Y 30,
# spinning_trail vel Y 300 / drag 4) dropped so everything rides the rune line.

## Q_cas: rune cone in front of Ryze that swings up while it fades.
## Single particle with rate 3 = three identical cones (burst rule).
func _mesh_spinring() -> Dictionary:
	return {
		"name": "mesh_spinring",
		"mesh": MESH + "ryze_base_q_cas_cone.json",
		"texture": TEX + "ryze_base_r_aura_runeline.png",
		"tex_div": Vector2(0.5, 1),
		"blend": 4, "single": true, "burst": 3,
		"emit_delay": 0.18, "life": 0.3,
		"spawn": Vector3(0, 40, 120),
		"vel": Vector3(0, 0, 50),
		"rot0": Vector3(-90, 1, 1),
		"rot_vel_keys": [
			[0.0, Vector3(1, 0, 0)],
			[0.3, Vector3(1, 0, 0)],
			[0.701, Vector3(600, 0, 0)],
		],
		"scale": Vector3(0.2, 0.2, 0.2),
		"scale_keys": [
			[0.0, Vector3(1, 1, 1)],
			[0.2, Vector3(3, 2, 3)],
			[1.0, Vector3(3, 1, 3)],
		],
		"uv_scroll": Vector2(0.05, 0.5),
		"color_keys": _ck([0.0, 0.4, 1.0], [
			Color(0.243137, 0.266667, 0.741176, 1),
			Color(0.129412, 0.419608, 0.576471, 0.435294),
			Color(0, 0.14902, 1, 0),
		]),
		"pass": -1, "capacity": 3,
	}


## Q_Mis: funnel around the warhead, pointing along the flight.
func _mesh_front_cone() -> Dictionary:
	return {
		"name": "mesh_front_cone",
		"mesh": MESH + "ryze_base_q_cas_ring.json",
		"texture": TEX + "ryze_base_w_prison_mult.png",
		"blend": 1, "bound": true,
		"rate": 10.0, "life": 0.3, "emitter_life": 0.55,
		"spawn": Vector3(0, 0, -40),
		"rot0": Vector3(0, 90, -90),
		"opacity": 1.8, "edge_fade": 0.35,
		"head_color": Color(0.24, 0.53, 1.0, 1.0),
		"scale": Vector3(0.5, 0.5, 0.5),
		"scale_keys": [[0.0, Vector3(1, 1, 1)], [1.0, Vector3(2, 2, 2)]],
		"uv_scroll": Vector2(0, -2),
		"uv_scroll_rand_min": Vector2(1, -1), "uv_scroll_rand_max": Vector2(1, -0.5),
		"birth_color": Color(0.03137255, 0.20392159, 0.5803922, 1),
		"color_keys": _ck([0.0, 0.1, 1.0], [
			Color(1, 1, 0.498039, 0),
			Color(1, 1, 1, 1),
			Color(1, 1, 1, 0),
		]),
		"pass": 3, "capacity": 6,
	}


## Q_Mis: rings left behind the missile, spinning around their own axis.
func _spinning_trail() -> Dictionary:
	return {
		"name": "spinning_trail",
		"mesh": MESH + "ryze_base_q_mis_ring.json",
		"texture": TEX + "ryze_base_q_mis_ring.png",
		"blend": 1,
		"rate": 10.0, "life": 0.3,
		"spawn": Vector3(0, 0, -40),
		"rot0": Vector3(90, 1, 1),
		"rot0_rand_min": Vector3(1, 1, 0), "rot0_rand_max": Vector3(1, 1, 360),
		"rot_vel": Vector3(0, 0, 400),
		"scale": Vector3(0.2, 0.2, 0.3),
		"scale_keys": [
			[0.0, Vector3(2.7, 2.7, 2.7)],
			[0.1, Vector3(3, 2, 3)],
			[1.0, Vector3(3, 3, 4)],
		],
		"color_keys": _ck([0.0, 0.2, 0.5, 1.0], [
			Color(0.031373, 0.203922, 0.580392, 0.011765),
			Color(0.031373, 0.203922, 0.580392, 0.654902),
			Color(0.254902, 0.278431, 0.729412, 0.435294),
			Color(0, 0.329412, 0.494118, 0),
		]),
		"alpha_ref": 7.0 / 255.0,
		"pass": 0, "capacity": 6,
	}
