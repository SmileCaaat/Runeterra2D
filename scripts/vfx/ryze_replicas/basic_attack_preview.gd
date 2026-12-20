extends Node3D

## Ryze BA_Mis + BA_Tar from Concat. 100 League units = 1 meter.
## Atlases are sampled in the shader (texDiv / frame). No baked alpha.

const TEX := "res://assets/vfx/ryze_replicas/textures/"

signal arrived

@onready var missile: Node3D = $Missile
@onready var impact: Node3D = $Impact

var _mis: Array = []
var _tar: Array = []
var _token := 0

@export var flight_time := 0.9
@export var loop_delay := 0.55
@export var start_pos := Vector3(0, 1.2, 3.2)
@export var end_pos := Vector3(0, 1.2, -3.2)
var runtime_target: Node3D
var runtime_target_offset := Vector3.ZERO


func _ready() -> void:
	_mis = [
		_add(_dark_background()),
		_add(_light_missile()),
		_add(_flash_rune()),
		_add(_bust_sparks()),
		_add(_trail()),
	]
	_tar = [
		_add(_dark_flash()),
		_add(_center_light()),
		_add(_outer_flash()),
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
		node.stop_emit()
	end_pos = hit_position
	_place(impact, end_pos, Vector3.FORWARD)
	for node in _tar:
		node.follow = impact
		node.begin()
	arrived.emit()


func _stop_emitters() -> void:
	for node in _mis + _tar:
		node.kill()


func _add(spec: Dictionary):
	var node := preload("res://scripts/vfx/ryze_replicas/lol_emitter.gd").new()
	node.name = str(spec["name"])
	add_child(node)
	node.configure(spec)
	return node


func _fire_once(token: int) -> void:
	_place(missile, start_pos, end_pos - start_pos)
	for node in _mis:
		node.follow = missile
		node.begin()
	if not await _fly(token):
		return
	for node in _mis:
		if str(node.spec.get("name", "")) == "light_shards_trail":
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
	var pos := start_pos.lerp(target, u)
	_place(missile, pos, target - start_pos)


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


func _dark_background() -> Dictionary:
	return {
		"name": "dark_background",
		"texture": TEX + "rzyra_base_q_mis_circle.png",
		"blend": 1, "orient": 1, "bound": true, "single": true, "burst": 1,
		"life": -1.0, "scale": Vector3(50, 20, 0), "rot_z": 90.0,
		"birth_color": Color(0.0196, 0.0039, 0.243, 1),
		"pass": -1, "capacity": 2,
	}


func _light_missile() -> Dictionary:
	return {
		"name": "light_missile",
		"texture": TEX + "ryze_base_missile_e_ba.png",
		"tex_div": Vector2(2, 2), "frames": 1,
		"blend": 4, "orient": 1, "bound": true, "single": true, "burst": 1,
		"life": 1.0, "scale": Vector3(120, 20, 0), "rot_z": 90.0,
		"birth_color": Color(0.129, 0.694, 0.659, 1),
		"pass": 0, "capacity": 2,
	}


func _flash_rune() -> Dictionary:
	return {
		"name": "flash_rune",
		"texture": TEX + "ryze_base_r_aura_shards.png",
		"tex_div": Vector2(2, 2), "frames": 4, "random_frame": true,
		"blend": 4, "orient": 0, "bound": true, "single": true, "burst": 1,
		"life": 0.2, "emitter_life": 0.1,
		"offset": Vector3(0, -29, 0),
		"scale": Vector3(50, 50, 0),
		"scale_keys": [Vector3(0, 0, 0), Vector3(0.5, 1, 1)],
		"birth_color": Color.WHITE,
		"color_keys": _ck([0.0, 0.3, 1.0], [
			Color(1, 1, 1, 0),
			Color(0.153, 1, 0.973, 1),
			Color(0.043, 0.267, 1, 0),
		]),
		"pass": 1, "capacity": 2,
	}


func _bust_sparks() -> Dictionary:
	return {
		"name": "bust_sparks",
		"texture": TEX + "ryze_base_shards.png",
		"tex_div": Vector2(2, 2), "frames": 4, "random_frame": true,
		"blend": 4, "orient": 1, "single": true, "burst": 10,
		"life": 0.4, "life_rand": Vector2(0.1, 1.0),
		"offset": Vector3(0, -40, 0),
		"vel": Vector3(500, 1000, 500),
		"vel_rand_min": Vector3(-1, 0.2, -1),
		"vel_rand_max": Vector3(1, 1, 1),
		"drag": 3.5,
		"scale": Vector3(10, 10, 10),
		"scale_rand_min": Vector3(1, 1, 1),
		"scale_rand_max": Vector3(3, 1, 1),
		"scale_keys": [Vector3(0, 1, 1), Vector3(1, 0, 1)],
		"birth_color": Color.WHITE,
		"color_keys": _ck([0.0, 0.1, 0.2, 1.0], [
			Color(0.153, 1, 0.973, 0),
			Color(0.4, 0.953, 1, 1),
			Color(0.345, 0.949, 1, 1),
			Color(0.204, 0.004, 1, 0),
		]),
		"pass": 1, "capacity": 16,
	}


func _trail() -> Dictionary:
	return {
		"name": "light_shards_trail",
		"texture": TEX + "ryze_base_shards.png",
		"tex_div": Vector2(2, 2), "frames": 4, "random_frame": true,
		"blend": 4, "orient": 1, "rate": 30.0, "emitter_life": 0.5,
		"life": 0.5, "life_rand": Vector2(0.7, 1.2),
		"offset_rand": Vector3(3, 0, 3),
		"offset": Vector3(0, 10, 0),
		"vel": Vector3(1, 200, 1),
		"vel_rand_min": Vector3(-100, 0.5, -100),
		"vel_rand_max": Vector3(100, 1, 100),
		"scale": Vector3(10, 20, 0),
		"scale_rand_min": Vector3(0.5, 1, 1),
		"scale_rand_max": Vector3(1, 3, 1),
		"scale_keys": [Vector3(0, 1, 0.5), Vector3(0.3, 1, 0.5), Vector3(1, 0.2, 0.2)],
		"birth_color": Color.WHITE,
		"color_keys": _ck([0.1, 0.7, 1.0], [
			Color(0.557, 0.882, 1, 1),
			Color(0, 0.051, 0.545, 1),
			Color(0.016, 0.110, 0.318, 0),
		]),
		"pass": 1, "capacity": 40,
	}


func _dark_flash() -> Dictionary:
	return {
		"name": "dark_flash",
		"texture": TEX + "ryze_base_q_circle_01.png",
		"blend": 1, "orient": 0, "single": true, "burst": 1,
		"alpha_from_luminance": true,
		"life": 0.3, "scale": Vector3(100, 100, 0),
		"birth_color": Color(0.106, 0.098, 0.259, 1),
		"color_keys": _ck([0.0, 1.0], [Color(1, 1, 1, 1), Color(1, 1, 1, 0)]),
		"pass": 0, "capacity": 2,
	}


func _center_light() -> Dictionary:
	return {
		"name": "center_light",
		"texture": TEX + "ryze_base_r_q_mis_center.png",
		"blend": 4, "orient": 0, "single": true, "burst": 1,
		"life": 0.2, "scale": Vector3(120, 120, 1),
		"scale_keys": [Vector3(0, 1, 1), Vector3(0.2, 0.5, 0.5), Vector3(1, 0, 0)],
		"birth_color": Color.WHITE,
		"color_keys": _ck([0.0, 0.2, 1.0], [
			Color(1, 1, 1, 1),
			Color(0.043, 0.953, 1, 1),
			Color(0.031, 0.204, 0.580, 0),
		]),
		"pass": 1, "capacity": 2,
	}


func _outer_flash() -> Dictionary:
	return {
		"name": "outer_flash",
		"texture": TEX + "ryze_base_e_flash_2x2.png",
		"tex_div": Vector2(2, 2), "frames": 4, "start_frame": 3,
		"blend": 4, "orient": 0, "single": true, "burst": 1,
		"life": 0.1, "scale": Vector3(40, 40, 0),
		"scale_keys": [Vector3(0, 0, 0), Vector3(0.2, 1, 1), Vector3(1, 1.5, 1.5)],
		"birth_color": Color.WHITE,
		"color_keys": _ck([0.3, 1.0], [
			Color(0.067, 0.361, 1, 1),
			Color(0.004, 0.051, 0.188, 1),
		]),
		"pass": 1, "capacity": 2,
	}
