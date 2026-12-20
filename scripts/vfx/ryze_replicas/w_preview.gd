extends Node3D

## Ryze W_cas + W_tar_empowered_kill. Point-and-click root: no missile, the
## target system plays on the dummy's feet. Rules: shared/vfx/CONVERSION_RULES.md.
## W_cas is Q_cas with three different values (rates, glow alpha).
## Not drawn yet: the textureMult layer on Mid_Bars_*.
const TEX := "res://assets/vfx/ryze_replicas/textures/"
const MESH := "res://assets/vfx/ryze_replicas/meshes/"
## FlexShape factors multiply by the bound object size. 200 makes the
## 0.005 birth-scale factor exactly 1; the dummy has no League bound size.
const TARGET_BOUND := 200.0
## Hand-tuned: the three Top_* rune rings read slightly small against the original.
const TOP_RING_SIZE := 1.2

signal arrived

@onready var cast_point: Node3D = $Cast
@onready var target_point: Node3D = $Target

var _cast: Array = []
var _tar: Array = []
var _cage: Node
var _token := 0

## Not in the particle bin: W cast time and root duration come from spell data.
@export var hit_delay := 0.25
@export var root_time := 1.5
## Hand-tuned: Mid_Wind_Walls keeps emitting for the whole animation. The last
## rune ring (Top_Ring) dies 3.35 s after the hit; walls live up to 1 s.
@export var cage_time := 2.35
@export var start_pos := Vector3(0, 0, 3.2)
@export var end_pos := Vector3(0, 0.02, -3.2)
var runtime_target: Node3D


func _ready() -> void:
	_cast = [
		_add(_cast_glow()),
		_add(_cast_motes()),
		_add(_cast_wisps()),
	]
	for spec in [
		_ground_dark(),
		_ground_wisps(false),
		_ground_wisps(true),
		_ground_glows(),
		_start_ground_flash(),
		_rune_ring("Start_Ground_Ring_Blur"),
		_rune_ring("Ground_Ring"),
		_rune_ring("Ground_Runes"),
		_rune_ring("Top_Runes_Inner"),
		_rune_ring("Top_Ring"),
		_rune_ring("Top_Hero-Rune"),
		_mid_bars(false),
		_mid_bars(true),
	]:
		spec["emit_first"] = true
		_tar.append(_add(spec))
	for spec in [_start_mid_blur(), _start_mid_ring_blur(), _mid_wind_walls()]:
		spec["emit_first"] = true
		_tar.append(_add_mesh(spec))
	_cage = _tar[-1]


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


func _stop_emitters() -> void:
	for node in _cast + _tar:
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
	var target := _current_target_position()
	_place(cast_point, start_pos, target - start_pos)
	_place(target_point, target, target - start_pos)
	for node in _cast:
		node.follow = cast_point
		node.begin()
	await get_tree().create_timer(hit_delay).timeout
	if token != _token or not is_inside_tree():
		return
	for node in _tar:
		node.follow = target_point
		node.begin()
	arrived.emit()
	await get_tree().create_timer(root_time).timeout
	if token != _token or not is_inside_tree():
		return
	for node in _tar:
		if node != _cage:
			node.stop_emit()
	await get_tree().create_timer(maxf(cage_time - root_time, 0.0)).timeout
	if token != _token or not is_inside_tree():
		return
	_cage.stop_emit()


func _current_target_position() -> Vector3:
	if is_instance_valid(runtime_target):
		return runtime_target.global_position + Vector3(0.0, 0.02, 0.0)
	return end_pos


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


func _flex(factor: float) -> float:
	return TARGET_BOUND * factor


# --- W_cas (same emitters as Q_cas) ---

func _cast_glow() -> Dictionary:
	return {
		"name": "body_centerglow",
		"texture": TEX + "ryze_base_w_glow.png",
		"blend": 1, "orient": 0, "bound": true, "single": true, "burst": 1,
		"life": 2.5, "emitter_life": 0.1,
		"offset": _league(-20, 150, 0),
		"scale": Vector3(105, 120, 0), "rot_z": 90.0,
		"scale_keys": [Vector3(0, 1, 1), Vector3(1, 2.2, 2.2)],
		"birth_color": Color(0, 0.0627451, 0.47450984, 0.35686275),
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
		"rate": 5.0, "emitter_life": 1.6,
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
		"pass": 10, "capacity": 24,
	}


func _cast_wisps() -> Dictionary:
	return {
		"name": "Wisps",
		"texture": TEX + "ryze_base_r_telewarning_wisps.png",
		"tex_div": Vector2(2, 2), "frames": 4, "random_frame": true,
		"blend": 4, "orient": 1, "bound": true, "local_vel": true,
		"rate": 40.0, "emitter_life": 1.7,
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
		"pass": 1, "capacity": 72,
	}


# --- W_tar_empowered_kill ---

func _ground_dark() -> Dictionary:
	return {
		"name": "Ground_Dark",
		"texture": TEX + "ryze_base_w_ground_decal.png",
		"blend": 2, "flat": true, "bound": true, "single": true, "burst": 1,
		"alpha_from_luminance": true,
		"emit_delay": 0.2, "life": root_time + 0.2,
		"offset": _league(0, 5, 0),
		"rot_rand": Vector2(1, 360),
		"scale": Vector3(200, 200, 0) * _flex(0.005),
		"birth_color": Color(0.15, 0.9, 0.3, 0.45),
		"color_keys": _ck([0.0, 0.3, 0.6, 1.0], [
			Color(1, 1, 1, 1),
			Color(1, 1, 1, 1),
			Color(1, 1, 1, 0.7),
			Color(1, 1, 1, 0),
		]),
		"pass": -130, "capacity": 2,
	}


func _ground_wisps(additive: bool) -> Dictionary:
	var spec := {
		"name": "Ground_Wisps_Add" if additive else "Ground_Wisps_Blend",
		"texture": TEX + "ryze_base_p_aura_tex.png",
		"tex_div": Vector2(2, 2), "frames": 4, "random_frame": true,
		"flat": true, "bound": true, "local_vel": true,
		"life": 0.4,
		"vel": _league(0, 50, 0),
		"rot_rand": Vector2(0, 360), "spin": 100.0,
		"scale": Vector3(100, 100, 0) * _flex(0.005),
		"scale_keys": [Vector3(0, 1, 1), Vector3(1, 1.5, 1.5)],
	}
	if additive:
		spec.merge({
			"blend": 4, "rate": 12.0,
			"birth_color": Color(1, 1, 1, 0.54901963),
			"color_keys": _ck([0.0, 0.4, 1.0], [
				Color(0.235294, 0.529412, 1, 0),
				Color(0.305882, 0.431373, 1, 0.904005),
				Color(0.486275, 0.65098, 1, 0),
			]),
			"pass": -100, "capacity": 8,
		})
	else:
		spec.merge({
			"blend": 1, "emit_delay": 0.3, "rate": 25.0,
			"color_keys": _ck([0.0, 0.4, 1.0], [
				Color(0.247059, 0, 0.741176, 0),
				Color(0.396078, 0.070588, 0.854902, 0.904005),
				Color(0.733333, 0.760784, 1, 0),
			]),
			"pass": -101, "capacity": 16,
		})
	return spec


func _ground_glows() -> Dictionary:
	return {
		"name": "Ground_Glows",
		"texture": TEX + "ryze_base_w_glow.png",
		"blend": 4, "flat": true, "bound": true,
		"emit_delay": 0.3, "rate": 26.0, "life": 0.8,
		"offset": _league(3.2 * _flex(0.1), 0, 0),
		"ring_angle": Vector2(-300, -100),
		"scale": Vector3(30, 30, 0),
		"scale_rand_min": Vector3(0.4, 0.4, 1),
		"scale_rand_max": Vector3(1, 1, 1),
		"scale_keys": [Vector3(0, 1.4, 1.4), Vector3(1, 0.3, 0.3)],
		"birth_color": Color(0.94117653, 0.8235295, 1, 0.121568635),
		"color_keys": _ck([0.0, 0.5, 1.0], [
			Color(1, 1, 1, 0),
			Color(1, 1, 1, 1),
			Color(1, 1, 1, 0),
		]),
		"pass": 0, "capacity": 32,
	}


func _start_ground_flash() -> Dictionary:
	return {
		"name": "Start_Ground_Flash",
		"texture": TEX + "ryze_base_w_glow.png",
		"blend": 4, "flat": true, "single": true, "burst": 1,
		"emit_delay": 0.2, "life": 0.16,
		"scale": Vector3(200, 200, 0),
		"scale_keys": [Vector3(0, 1.4, 1.4), Vector3(1, 0.3, 0.3)],
		"birth_color": Color(0.90196085, 0.8313726, 1, 0.3137255),
		"pass": 0, "capacity": 2,
	}


## Flat rune rings. All rise at 700 with drag 20 (settle 35 units up) and
## spin by an animated rate. Rate 1 with a short emitter life: two rings each.
func _rune_ring(ring_name: String) -> Dictionary:
	var snap_in := [
		Vector3(0, 4.8, 4.8), Vector3(0.04, 1.02, 1.02), Vector3(0.07, 1.35, 1.35),
		Vector3(0.1, 1.2, 1.2), Vector3(1, 1.2, 1.2),
	]
	var fade := [0.0, 0.03, 0.87, 1.0]
	var rings := {
		"Start_Ground_Ring_Blur": {
			"texture": "ryze_base_r_circle_rune_empowered_blur.png",
			"emit_delay": 0.1, "emitter_life": 1.1, "height": 0.0,
			"birth_color": Color(0.91372555, 0.654902, 1, 0.5058824),
			"color_keys": _ck([0.0, 0.01, 0.1, 1.0], [
				Color(0, 0, 0, 0), Color(1, 1, 1, 1), Color(0, 0, 0, 0), Color(0, 0, 0, 0),
			]),
			"rot_rand": Vector2(0, 360), "spin_keys": [Vector2(0, 30), Vector2(1, -120)],
			"scale_keys": snap_in, "pass": -91,
		},
		"Ground_Ring": {
			"texture": "ryze_base_r_circle_rune_empowered.png",
			"emit_delay": 0.1, "emitter_life": 1.1, "height": 0.0,
			"birth_color": Color(0.91372555, 0.654902, 1, 0.5058824),
			"color_keys": _ck([0.0, 0.12, 0.5, 1.0], [
				Color(0, 0, 0, 0),
				Color(0.831373, 0.831373, 0.831373, 1),
				Color(0.815686, 0.815686, 0.815686, 1),
				Color(0, 0, 0, 0),
			]),
			"rot_rand": Vector2(0, 360), "spin_keys": [Vector2(0, 30), Vector2(1, -120)],
			"scale_keys": snap_in, "pass": -90,
		},
		"Ground_Runes": {
			"texture": "ryze_base_r_circle_rune_outer.png",
			"emit_delay": 0.2, "emitter_life": 1.2, "height": 0.0,
			"birth_color": Color(0.8705883, 0.8588236, 1, 1),
			"color_keys": _ck(fade, [
				Color(0, 0, 0, 0),
				Color(1, 1, 1, 1),
				Color(0.694118, 0.694118, 0.694118, 1),
				Color(0, 0, 0, 0),
			]),
			"rot_rand": Vector2(0, 360), "spin_keys": [Vector2(0, 10), Vector2(1, -40)],
			"scale_keys": [Vector3(0, 1.3, 1.3)], "pass": -90,
		},
		"Top_Runes_Inner": {
			"texture": "ryze_base_r_circle_rune_inner_empowered.png",
			"emit_delay": 0.15, "emitter_life": 1.15, "height": 160.0,
			"color_keys": _ck(fade, [
				Color(0, 0, 0, 0),
				Color(0.654902, 0.654902, 0.654902, 1),
				Color(0.933333, 0.933333, 0.933333, 1),
				Color(0, 0, 0, 0),
			]),
			"rot_rand": Vector2(1, 1), "spin_keys": [Vector2(0, 45), Vector2(1, -180)],
			"pass": -90,
		},
		"Top_Ring": {
			"texture": "ryze_base_r_circle_rune_empowered.png",
			"emit_delay": 0.35, "emitter_life": 1.35, "height": 160.0,
			"birth_color": Color(0.8431373, 0.6509804, 1, 1),
			"color_keys": _ck(fade, [
				Color(0, 0, 0, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(0, 0, 0, 0),
			]),
			"rot_rand": Vector2(1, 1), "spin_keys": [Vector2(0, 30), Vector2(1, -120)],
			"scale_keys": [Vector3(0, 1.2, 1.2)], "pass": 0,
		},
		"Top_Hero-Rune": {
			"texture": "ryze_base_w_empowered_hero_rune.png",
			"emit_delay": 0.3, "emitter_life": 1.3, "height": 160.0,
			"color_keys": _ck(fade, [
				Color(0, 0, 0, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(0, 0, 0, 0),
			]),
			"rot_rand": Vector2(115, 115), "spin_keys": [Vector2(0, 5), Vector2(1, -20)],
			"scale_keys": [Vector3(0, 0.7, 0.7)], "pass": 0,
		},
	}
	var ring: Dictionary = rings[ring_name]
	var size := TOP_RING_SIZE if float(ring["height"]) > 0.0 else 1.0
	var spec := {
		"name": ring_name,
		"blend": 5, "flat": true, "bound": true, "local_vel": true,
		"rate": 1.0, "life": 2.0,
		"offset": _league(0, float(ring["height"]) * _flex(0.005), 0),
		"vel": _league(0, 700, 0), "drag": 20.0,
		"scale": Vector3(95, 95, 0) * _flex(0.005) * size,
		"capacity": 3,
	}
	for key in ring:
		if key == "texture":
			spec["texture"] = TEX + str(ring[key])
		elif key != "height":
			spec[key] = ring[key]
	return spec


## Mid_Bars_Front spawns on the camera-facing half (League 0..170 deg around Y),
## Mid_Bars_Back on the far half (180..360). League is left-handed, so the
## angle flips sign in our right-handed local frame.
func _mid_bars(front: bool) -> Dictionary:
	var spec := {
		"name": "Mid_Bars_Front" if front else "Mid_Bars_Back",
		"texture": TEX + "ryze_base_w_bars_v2.png",
		"blend": 4, "upright": true, "bound": true,
		"emit_delay": 0.3, "life": 1.5,
		"offset": _league(3.7 * _flex(0.1), 100, 0),
		"ring_angle": Vector2(-170, 0) if front else Vector2(-360, -180),
		"rot_z": 90.0,
		"scale_keys": [Vector3(0, 2, 2), Vector3(0.1, 4, 5), Vector3(1, 4, 3)],
		"pass": -100, "capacity": 32,
	}
	if front:
		spec.merge({
			"rate": 16.0,
			"scale": Vector3(35, 15, 0) * _flex(0.005),
			"birth_color": Color(0.7568628, 0.7058824, 0.95294124, 1),
			"color_keys": _ck([0.0, 0.2, 0.7, 1.0], [
				Color(0.666667, 0.709804, 0.709804, 1),
				Color(0.439216, 0.709804, 0.588235, 1),
				Color(0.956863, 0.654902, 0.654902, 1),
				Color(0.784314, 0.894118, 0.854902, 0),
			]),
		})
	else:
		spec.merge({
			"rate": 12.0, "emitter_life": 2.3,
			"scale": Vector3(35, 22, 0) * _flex(0.005),
			"birth_color": Color(0.5254902, 0.44705886, 0.95294124, 0.49411768),
			"color_keys": _ck([0.0, 0.2, 0.7, 1.0], [
				Color(0.666667, 0.709804, 0.709804, 1),
				Color(0.439216, 0.709804, 0.588235, 1),
				Color(0.956863, 0.654902, 0.654902, 1),
				Color(0.788235, 0.894118, 0.854902, 1),
			]),
		})
	return spec


# --- W_tar_empowered_kill mesh emitters ---
# Spec vectors stay in League axis order (Y up); lol_mesh_emitter converts them.

func _start_mid_blur() -> Dictionary:
	return {
		"name": "Start_Mid_Blur",
		"mesh": MESH + "ryze_base_w_rune_mesh.json",
		"texture": TEX + "ryze_base_w_prison_mult.png",
		"blend": 4, "single": true,
		"emit_delay": 0.2, "life": 0.2,
		"spawn": Vector3(10, 0, 0),
		"spawn_rand_min": Vector3(0, 1, 1), "spawn_rand_max": Vector3(1, 1, 1),
		"ring_angle": Vector2(-360, 0),
		"rot_rand": Vector2(1, 360),
		"scale": Vector3(0.6, 0.6, 0.6) * _flex(0.005),
		"uv_scroll": Vector2(0, 2),
		"color_keys": _ck([0.0, 1.0], [
			Color(0.74902, 0.984314, 1, 1),
			Color(0.258824, 0.239216, 0.494118, 0),
		]),
		"pass": 1, "capacity": 1,
	}


func _start_mid_ring_blur() -> Dictionary:
	return {
		"name": "Start_Mid_Ring_Blur",
		"mesh": MESH + "ryze_base_w_bars.json",
		"texture": TEX + "ryze_base_w_bar_blur.png",
		"blend": 5, "single": true,
		"emit_delay": 0.2, "life": 0.15,
		"uv_offset": Vector2(0, 0.2), "clamp_uv": true,
		"scale_keys": [
			[0.0, Vector3(1, 0, 1)],
			[0.2, Vector3(1, 1.0200001, 1)],
			[0.4, Vector3(1, 1.4025, 1)],
			[0.65, Vector3(1, 1.4875001, 1)],
			[0.8, Vector3(1, 1.4875001, 1)],
			[1.0, Vector3(1, 1.7, 1)],
		],
		"birth_color": Color(0.9215687, 0.8313726, 1, 1),
		"color_keys": _ck([0.0, 1.0], [
			Color(1, 1, 1, 1),
			Color(0.890196, 0.835294, 1, 1),
		]),
		"pass": 0, "capacity": 1,
	}


## The wind-wall cage. Emits until the root ends; each wall lives 0.5..1 s.
func _mid_wind_walls() -> Dictionary:
	return {
		"name": "Mid_Wind_Walls",
		"mesh": MESH + "ryze_base_w_rune_mesh.json",
		"texture": TEX + "ryze_base_r_core_2x2.png",
		"tex_div": Vector2(0.5, 2),
		"blend": 1, "bound": true,
		"rate": 10.0, "life": 1.0, "life_rand": Vector2(0.5, 1),
		"spawn": Vector3(10, 0, 0),
		"spawn_rand_min": Vector3(0, 1, 1), "spawn_rand_max": Vector3(1, 1, 1),
		"ring_angle": Vector2(-360, 0),
		"rot_rand": Vector2(1, 360), "spin": 60.0,
		"scale": Vector3(1, 0.7, 1) * _flex(0.005),
		"scale_rand_min": Vector3(0.7, 1, 0.7), "scale_rand_max": Vector3(0.8, 1, 0.8),
		"uv_scroll": Vector2(0.1, 0.4),
		"uv_scroll_rand_min": Vector2(1, 1), "uv_scroll_rand_max": Vector2(1, 1.2),
		"birth_color": Color(1, 1, 1, 0.38431376),
		"color_keys": _ck([0.0, 0.2, 0.65, 1.0], [
			Color(0.180392, 0.023529, 0.803922, 0),
			Color(0.4, 0.25098, 1, 0.694118),
			Color(0.6, 0.564706, 1, 0.486275),
			Color(0.631373, 0.619608, 1, 0),
		]),
		"pass": 1, "capacity": 12,
	}
