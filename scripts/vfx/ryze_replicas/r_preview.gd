extends Node3D

## Ryze R teleport: Start_Ally + End_Ally (or End_Enemy) channel together,
## Interrupted cancels mid-channel. Rules: shared/vfx/CONVERSION_RULES.md.
## Pillar rays are rendered as upright textured quads; ray geometry, birthRotation0, and scale0.z remain approximate.
## Not drawn: DISTORTION, RunesIgnite (birthScale dynamics stay 0).
## Space while channeling → interrupt. Space while idle → cast.
const TEX := "res://assets/vfx/ryze_replicas/textures/"
const MESH := "res://assets/vfx/ryze_replicas/meshes/"
## FlexShape × bound size. 200 makes birth-scale factor 0.005 → ×1.
const TARGET_BOUND := 200.0
signal arrived
signal interrupted

@onready var start_point: Node3D = $Start
@onready var end_point: Node3D = $End

var _start: Array = []
var _end_ally: Array = []
var _end_enemy: Array = []
var _interrupt: Array = []
var _token := 0
var _channeling := false

## Not in the particle bin: channel length until teleport lands (~End arrival 2.8).
@export var channel_time := 2.8
@export var enemy_arrival := false
@export var start_pos := Vector3(0, 0.02, 3.2)
@export var end_pos := Vector3(0, 0.02, -3.2)


func _ready() -> void:
	_start = [
		_add_mesh(_aoe_ring_runes()),
		_add_mesh(_aoe_ring()),
		_add_mesh(_wrap()),
		_add_mesh(_wrap_layer("WrapLayerInner", 0.62, 250.0, Vector2(0.8, 1.15), 0.18)),
		_add_mesh(_wrap_layer("WrapLayerMiddle", 0.78, -190.0, Vector2(1.2, 0.7), 0.22)),
		_add_mesh(_wrap_layer("WrapLayerOuter", 0.9, 145.0, Vector2(0.65, 1.35), 0.2)),
		_add(_pillar(true)),
		_add(_motes_gather_start()),
		_add(_edge_motes()),
		_add_mesh(_edge_start()),
		_add(_ground_shadow_start()),
		_add(_flash_open_start()),
		_add(_rune_draw1()),
	]
	_end_ally = _build_end(false)
	_end_enemy = _build_end(true)
	_interrupt = [
		_add(_flash_open_interrupt()),
		_add(_motes_gather_interrupt()),
	]


func _build_end(enemy: bool) -> Array:
	var nodes: Array = []
	if enemy:
		nodes.append(_add_mesh(_enemy_aoe()))
	nodes.append_array([
		_add_mesh(_energy_before()),
		_add(_ground_shadow_pre()),
		_add(_ground_shadow_end()),
		_add_mesh(_edge_end()),
		_add(_gather_sparks()),
		_add(_wisps_end()),
		_add_mesh(_energy_arrival()),
		_add(_pillar(false)),
		_add(_flash_burst(enemy)),
		_add(_mote_burst_end()),
	])
	return nodes


func _unhandled_input(event: InputEvent) -> void:
	if get_parent() != get_tree().root:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		play()
		get_viewport().set_input_as_handled()


func play() -> void:
	if _channeling:
		_do_interrupt()
		return
	_token += 1
	var token := _token
	_stop_emitters()
	_fire_channel(token)


func stop() -> void:
	_token += 1
	_channeling = false
	_stop_emitters()


func _do_interrupt() -> void:
	_token += 1
	var token := _token
	_channeling = false
	_stop_emitters()
	_place(start_point, start_pos, end_pos - start_pos)
	for node in _interrupt:
		node.follow = start_point
		node.begin()
	interrupted.emit()
	await get_tree().create_timer(0.8).timeout
	if token != _token or not is_inside_tree():
		return
	for node in _interrupt:
		node.kill()


func _stop_emitters() -> void:
	for node in _start + _end_ally + _end_enemy + _interrupt:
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


func _fire_channel(token: int) -> void:
	_channeling = true
	_place(start_point, start_pos, end_pos - start_pos)
	_place(end_point, end_pos, end_pos - start_pos)
	for node in _start:
		node.follow = start_point
		node.begin()
	var end_nodes: Array = _end_enemy if enemy_arrival else _end_ally
	for node in end_nodes:
		node.follow = end_point
		node.begin()
	await get_tree().create_timer(channel_time).timeout
	if token != _token or not is_inside_tree():
		return
	if not _channeling:
		return
	_channeling = false
	arrived.emit()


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


## Mesh birthScale keeps League signs (negative flips the SCB). Only swap 0 →
## epsilon so Basis.from_scale does not wipe an axis; lol_mesh_emitter does the same.
func _mesh_scale(v: Vector3) -> Vector3:
	return Vector3(
		v.x if absf(v.x) > 0.0001 else 0.0001,
		v.y if absf(v.y) > 0.0001 else 0.0001,
		v.z if absf(v.z) > 0.0001 else 0.0001,
	)


func _drag(v: Vector3) -> float:
	return (v.x + v.y + v.z) / 3.0


func _sk(pairs: Array) -> Array:
	## Mesh scale_keys: [t, Vector3]. Particle scale_keys: Vector3(t, x, y).
	return pairs


func _sample_curve(keys: Array, t: float) -> float:
	if keys.is_empty():
		return 1.0
	var first: Vector2 = keys[0]
	if t <= first.x:
		return first.y
	for i in range(1, keys.size()):
		var next: Vector2 = keys[i]
		if t <= next.x:
			var prev: Vector2 = keys[i - 1]
			return lerpf(prev.y, next.y, (t - prev.x) / maxf(next.x - prev.x, 0.0001))
	var last: Vector2 = keys[-1]
	return last.y


# --- Start_Ally ---

func _aoe_ring_runes() -> Dictionary:
	return {
		"name": "AoeRingRunes",
		"mesh": MESH + "ryze_base_r_portal_edgerunes.json",
		"texture": TEX + "ryze_base_r_aoe_runes.png",
		"mult_texture": TEX + "ryze_base_r_edgerunesreveal.png",
		"mult_scroll": Vector2(0.0, -0.47),
		"mult_uv_offset": Vector2(0.0, 0.95),
		"blend": 4, "bound": true, "single": true, "burst": 1, "emit_first": true,
		"life": 3.0, "emitter_life": 0.2,
		"spawn": Vector3(0, -30, 0),
		"spawn_rand_min": Vector3(1, 0.8, 1), "spawn_rand_max": Vector3(1, 1, 1),
		"vel": Vector3(0, 200, 0), "drag": Vector3(5, 5, 5),
		"rot0": Vector3(0, -108, 0),
		"scale": _mesh_scale(Vector3(-4.7, 0, 4.7)),
		"scale_keys": _sk([
			[0.0, Vector3(0.5, 1, 0.5)], [0.05, Vector3(0.94, 1, 0.94)],
			[0.1, Vector3.ONE], [0.15, Vector3(1.02, 1, 1.02)],
			[0.7, Vector3(1.02, 1, 1.02)], [0.75, Vector3(1.05, 1, 1.05)],
			[0.8, Vector3(1.04, 1, 1.04)], [0.9, Vector3(1.03, 1, 1.03)],
		]),
		"color_keys": _ck([0.0, 0.05, 0.1, 0.69, 0.7, 0.73, 0.77, 0.85], [
			Color(1, 1, 1, 0), Color(0, 1, 0.913725, 0), Color(0.435294, 0.690196, 1, 1),
			Color(0.466667, 0.72549, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 1),
			Color(0, 0.517647, 1, 1), Color(0.12549, 0, 0.227451, 0),
		]),
		"pass": 11, "capacity": 2,
	}


func _aoe_ring() -> Dictionary:
	var spec := _aoe_ring_runes()
	spec.merge({
		"name": "AoeRing",
		"mesh": MESH + "ryze_base_r_portal_edgerunesring.json",
		"texture": TEX + "ryze_base_r_aoe_circle.png",
		"rot0": Vector3(0, -72, 0),
		"scale": _mesh_scale(Vector3(-4.87, 0, -4.87)),
		"edge_fade_x": 0.1,
	}, true)
	return spec


func _pillar(start: bool) -> Dictionary:
	## VfxPrimitiveRay approximation: multiply Concat birthScale0 by its raw scale0 X/Y curve values.
	var times := [0.0, 0.1, 0.15, 0.25, 0.59, 0.64, 0.7] if start else [0.0, 0.1, 0.3, 0.5, 1.0]
	var curves := [
		Vector3(12, 0, 0), Vector3(10, 0.45, -30), Vector3(5, 1, -60),
		Vector3(1, 2.3, -100), Vector3(1, 3, -100), Vector3(4, 5, -100), Vector3(0, 0, 0),
	] if start else [
		Vector3(9, 0, 0), Vector3(8, 0.3, -20), Vector3(2, 3, -50),
		Vector3(0.5, 4, -100), Vector3(0.1, 4.4, -100),
	]
	var color_times := [0.0, 0.5, 1.0] if start else [0.0, 0.4, 0.6, 0.8]
	var colors := [
		Color(0.721569, 1, 0.992157, 1), Color(0.27730906, 0.815686, 0.992157, 1),
		Color(0.70742047, 0.309804, 0.992157, 0),
	] if start else [
		Color(0.721569, 1, 0.992157, 1), Color(0, 0.65098, 0.992157, 0.615702),
		Color(0, 0.105882, 0.45133418, 0.32549), Color(0.15280306, 0, 0.29570147, 0),
	]
	var scale_keys: Array[Vector3] = []
	for i in times.size():
		## `scale0` X and Y are multipliers, not normalized fractions. Keep Z unmapped by the quad approximation.
		scale_keys.append(Vector3(times[i], curves[i].x, curves[i].y))
	return {
		"name": "PillarStart" if start else "PillarArrival",
		"texture": TEX + "ryze_base_r_spikeray.png",
		"blend": 4, "orient": 1, "bound": true, "single": true, "emit_first": true,
		"upright": true,
		"life": 1.5 if start else 0.6, "emitter_life": 1.0 if start else 0.6,
		"emit_delay": 0.0 if start else 2.8,
		"scale": Vector3(50, 390 if start else 290, 0),
		"scale_keys": scale_keys,
		"color_keys": _ck(color_times, colors),
		"pass": 1, "capacity": 1,
	}


func _wrap() -> Dictionary:
	## portal_dome SCB is a swoosh shell (rim→arch), not a closed hemisphere.
	## Concat birthScale is kept separate from particle-age scale0 in scale_keys.
	## Keep Concat's downward sign; user requested a small +0.5 Y lift from source.
	return {
		"name": "Wrap",
		"mesh": MESH + "ryze_base_r_portal_dome.json",
		"texture": TEX + "ryze_base_r_portaldome_swoosh.png",
		"blend": 4, "bound": true, "emit_first": true,
		"screen_warp": true, "warp_strength": 0.012, "warp_glow": 0.28,
		"rate": 20.0, "emitter_life": 1.85, "emit_delay": 1.0,
		"life": 0.4, "life_rand": Vector2(0.2, 1.0),
		"spawn": Vector3(0, 30, 0),
		"rot0": Vector3(0, 1, 0),
		"rot0_rand_min": Vector3(1, 0, 1), "rot0_rand_max": Vector3(1, 360, 1),
		"scale": _mesh_scale(Vector3(-4.2, -10.5, 4.2)),
		"birth_scale_keys": _sk([
			[0.0, _mesh_scale(Vector3(-1.68, -5.0, 1.68))],
			[0.075, _mesh_scale(Vector3(-2.1, -5.0, 2.1))],
			[0.15, _mesh_scale(Vector3(-4.2, -6.1, 4.2))],
		]),
		"scale_keys": _sk([
			[0.0, Vector3.ONE],
			[0.6, Vector3(0.8, 1.0, 0.8)],
			[0.8, Vector3(0.8, 1.0, 0.8)],
		]),
		"uv_scroll": Vector2(0.5, 0.5),
		"uv_offset": Vector2(1.0, -0.1),
		"color_keys": _ck([0.0, 0.2, 0.5, 0.8], [
			Color(0.203922, 0, 0.32549, 0),
			Color(0.329412, 0.678431, 1, 0.419593),
			Color(0, 0.207843, 0.901961, 0.450996),
			Color(0.584314, 0, 1, 0),
		]),
		"pass": 0, "capacity": 48,
	}


func _wrap_layer(layer_name: String, size: float, spin: float, uv_flow: Vector2, layer_opacity: float) -> Dictionary:
	## Extra translucent shells make the source dome's layered, rotating portal readable in the Godot preview.
	var spec := _wrap()
	spec.merge({
		"name": layer_name,
		"single": true, "burst": 1,
		"life": 1.85, "life_rand": Vector2.ONE,
		"scale": _mesh_scale(Vector3(-4.2, -10.5, 4.2) * size),
		"birth_scale_keys": [],
		"uv_scroll": uv_flow,
		"rot_vel": Vector3(0.0, spin, 0.0),
		"opacity": layer_opacity,
		"warp_strength": 0.026, "warp_glow": 0.38,
		"pass": 1, "capacity": 1,
	}, true)
	return spec


func _motes_gather_start() -> Dictionary:
	return {
		"name": "MotesGather",
		"texture": TEX + "ryze_base_z_brightspark.png",
		"blend": 4, "flat": true, "bound": true, "local_vel": true,
		## Begin gathering with Edge's contraction at channel arrival; last spark reaches center and fades shortly after Edge closes.
		"rate": 50.0, "emitter_life": 0.1, "emit_delay": 2.8, "emit_first": true,
		"life": 0.3,
		"offset": _league(500, 10, 0),
		"ring_angle": Vector2(-360, 0),
		"vel": _league(-2600, 0, 0),
		"drag": _drag(Vector3(4, 4, 4)),
		"spin": -300.0,
		"scale": Vector3(20, 70, 0),
		"scale_keys": [
			Vector3(0, 0.5, 0.5), Vector3(0.3, 1.7, 1.7), Vector3(0.5, 2, 2),
			Vector3(0.8, 2, 2), Vector3(0.9, 2.3, 2.3), Vector3(1, 0, 0),
		],
		"color_keys": _ck([0.0, 0.5, 1.0], [
			Color(1, 1, 1, 1), Color(0.133333, 0.72549, 1, 1), Color(1, 1, 1, 0),
		]),
		"pass": 10, "capacity": 64,
	}


func _edge_motes() -> Dictionary:
	return {
		"name": "EdgeMotes",
		"texture": TEX + "ryze_base_z_brightspark.png",
		"blend": 4, "flat": true, "bound": true, "local_vel": true,
		"rate": 100.0, "emitter_life": 1.8, "emit_delay": 0.9, "emit_first": true,
		"life": 0.4,
		"spawn": _league(320, 30, 0),
		"spawn_rand_min": _league(0.8, 1, 1),
		"spawn_rand_max": _league(1, 1, 1),
		"ring_angle": Vector2(-360, 0),
		"vel": _league(1, 1, 0),
		"drag": _drag(Vector3(3, 0, 3)),
		"spin": -300.0,
		"scale": Vector3(20, 50, 0),
		"scale_keys": [
			Vector3(0, 0.5, 0.5), Vector3(0.3, 1.7, 1.7), Vector3(0.5, 2, 2),
			Vector3(0.8, 2, 2), Vector3(0.9, 2.3, 2.3), Vector3(1, 0, 0),
		],
		"color_keys": _ck([0.0, 0.5, 1.0], [
			Color(1, 1, 1, 1), Color(0.133333, 0.72549, 1, 1), Color(1, 1, 1, 0),
		]),
		"pass": 10, "capacity": 96,
	}


func _edge_start() -> Dictionary:
	var f := _flex(0.005)
	## Concat birthRotation0 X probability [-10,10] tilts the three Edge meshes slightly; Y remains zero.
	return {
		"name": "Edge",
		"mesh": MESH + "ryze_base_r_portal_edge.json",
		"texture": TEX + "ryze_base_r_portalsolidedge.png",
		"mult_texture": TEX + "ryze_base_r_edgemult.png",
		"mult_scroll": Vector2(1.3, -1.5),
		"tex_div": Vector2(1, 2),
		"uv_offset": Vector2(1.0, 0.0),
		"blend": 4, "bound": true, "single": true, "burst": 3, "emit_first": true,
		"screen_warp": true, "warp_strength": 0.035, "warp_glow": 0.72,
		"opacity": 0.86, "edge_fade_start": 0.4, "edge_fade_end": 0.997, "edge_fade_width": 0.09,
		"use_gradient": true,
		"gradient_start": Color(0.08, 0.22, 0.9), "gradient_end": Color(0.58, 0.96, 1.0),
		## Starts with Wrap at 1 s, holds through channel completion, then contracts over the final 0.2 s.
		"life": 2.0, "emitter_life": 3.0, "emit_delay": 1.0,
		"spawn": Vector3(0, 10, 0),
		"rot0": Vector3(1, 0, 0),
		"rot0_rand_min": Vector3(-10, 1, 1), "rot0_rand_max": Vector3(10, 1, 1),
		"rot_vel": Vector3(0, -400, 0),
		"scale": _mesh_scale(Vector3(2.5, 0, 2.6) * f),
		"color_keys": _ck([0.0, 0.16, 0.54, 0.86, 1.0], [
			Color(0.1, 0.3, 1.0, 0.0), Color(0.2, 0.58, 1.0, 0.72),
			Color(0.52, 0.92, 1.0, 0.64), Color(0.22, 0.52, 1.0, 0.2), Color(0.1, 0.3, 1.0, 0.0),
		]),
		"scale_keys": _sk([
			[0.0, Vector3(0.5, 0.5, 0.4)], [0.2, Vector3(1.7, 1.7, 1.55)],
			[0.5, Vector3(2, 2, 1.85)], [0.82, Vector3(2, 2, 1.95)],
			[0.9, Vector3(2.2, 2.2, 2.1)], [0.96, Vector3(1.0, 1, 1.0)],
			[1.0, Vector3.ZERO],
		]),
		"pass": 0, "capacity": 6,
	}


func _ground_shadow_start() -> Dictionary:
	var f := _flex(0.005)
	return {
		"name": "groundShadow",
		"texture": TEX + "ryze_base_r_portalshadow.png",
		"blend": 1, "flat": true, "bound": true, "single": true, "burst": 1,
		"emit_first": true, "emit_delay": 1.0,
		"life": 1.35, "emitter_life": 1.1,
		"rot_rand": Vector2(0, 360),
		"scale": Vector3(190, 190, 0) * f,
		"uniform_scale": true,
		"scale_keys": [
			Vector3(0, 0.5, 0.5), Vector3(0.3, 1.7, 1.7), Vector3(0.5, 2, 2),
			Vector3(0.8, 2, 2), Vector3(0.9, 2.3, 2.3), Vector3(1, 0, 0),
		],
		"birth_color": Color.WHITE,
		"color_keys": _ck([0.0, 0.22, 0.68, 0.92, 1.0], [
			Color(0.05, 0.12, 0.5, 0.0), Color(0.08, 0.28, 0.82, 0.56),
			Color(0.12, 0.68, 1.0, 0.42), Color(0.1, 0.42, 0.9, 0.18), Color(0.05, 0.12, 0.5, 0.0),
		]),
		"radial_softness": 0.82, "radial_color_strength": 0.55,
		"radial_inner_color": Color(0.05, 0.18, 0.68), "radial_outer_color": Color(0.2, 0.92, 1.0),
		"pass": -10, "capacity": 2,
	}


func _flash_open_start() -> Dictionary:
	return {
		"name": "FlashOpen",
		"texture": TEX + "ryze_base_z_flare-omnimax.png",
		"blend": 4, "orient": 0, "bound": true, "emit_first": true,
		"rate": 0.33, "emitter_life": 2.5, "emit_delay": 1.0,
		"life": 0.3,
		"scale": Vector3(500, 500, 0), "uniform_scale": true,
		"scale_keys": [Vector3(0, 0, 0), Vector3(0.2, 1, 1), Vector3(1, 0, 0)],
		"color_keys": _ck([0.0, 0.9, 1.0], [
			Color(1, 1, 1, 1), Color(0.67451, 0.898039, 1, 1), Color(1, 0, 0.984314, 1),
		]),
		"pass": 20, "capacity": 4,
	}


func _rune_draw1() -> Dictionary:
	return {
		"name": "RuneDraw1",
		"texture": TEX + "ryze_base_r_slicerunes.png",
		"tex_div": Vector2(2, 2), "frames": 4, "random_frame": true,
		"blend": 4, "flat": true, "bound": true, "local_vel": true, "emit_first": true,
		"rate": 25.0, "emitter_life": 0.3,
		"life": 2.0,
		"offset": _league(200, 10, 0),
		"ring_sweep": Vector2(0, 339),
		"vel": _league(-500, 0, 0),
		"scale": Vector3(50, 60, 0),
		"scale_keys": [Vector3(0, 1, 1), Vector3(0.6, 1, 1), Vector3(1, 0.5, 0.5)],
		"birth_color": Color(0, 0.53333336, 1, 0.21176472),
		"color_keys": _ck([0.0, 0.1, 0.6, 0.8, 1.0], [
			Color(0, 0, 0, 1), Color(1, 1, 1, 0.650996), Color(1, 1, 1, 0.615702),
			Color(0.556863, 0.882353, 1, 0.160784), Color(0, 0, 0, 0),
		]),
		"pass": -1, "capacity": 16,
	}


# --- End_Ally / End_Enemy shared ---

func _enemy_aoe() -> Dictionary:
	var f := _flex(0.005)
	## Concat blendMode 1 / pass 2 (not additive pass 0).
	return {
		"name": "EnemyAoE",
		"mesh": MESH + "ryze_base_r_portal_edge.json",
		"texture": TEX + "ryze_base_r_portalsolidedge_enemy.png",
		"mult_texture": TEX + "ryze_base_r_edgemultenemy.png",
		"mult_scroll": Vector2(0.25, -0.75),
		"tex_div": Vector2(1, 2),
		"uv_offset": Vector2(1.0, 0.0),
		"blend": 1, "bound": true, "single": true, "burst": 3, "emit_first": true,
		"life": 3.0, "emitter_life": 2.0,
		"spawn": Vector3(0, 10, 0),
		"rot0": Vector3(0, 1, 0),
		"rot_vel": Vector3(0, -100, 0),
		"scale": _mesh_scale(Vector3(5, 0, 5.1) * f),
		"birth_color": Color(1, 0, 0.015686275, 0.3803922),
		"color_keys": _ck([0.0, 0.1, 0.9, 1.0], [
			Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0),
		]),
		"pass": 2, "capacity": 6,
	}


func _energy_before() -> Dictionary:
	## birth_scale_keys follow Concat birthScale0 over emitter age; scale_keys are particle-age scale0.
	## life_dyn is constant 1.1 — no life_rand in Concat (removed invented 0.8..1.2).
	return {
		"name": "EnergyBefore",
		"mesh": MESH + "ryze_base_r_energyring.json",
		"texture": TEX + "ryze_base_z_energylines.png",
		"mult_texture": TEX + "ryze_base_r_edgemult.png",
		"mult_scroll": Vector2(-0.2, 0),
		"uv_offset": Vector2(1.0, 0.0),
		"blend": 4, "emit_first": true,
		"rate": 4.0, "emitter_life": 2.5,
		"life": 1.1,
		"spawn": Vector3(0, 100, 0),
		"rot0": Vector3(0, -90, 0),
		"drag": Vector3(5, 2, 5),
		"scale": Vector3(2.7, 8, 2.7),
		"birth_scale_keys": _sk([
			[0.0, Vector3(2.7, 8, 2.7)], [0.3, Vector3(2.16, 8, 2.16)],
			[1.0, Vector3(1.89, 8, 1.89)],
		]),
		"scale_keys": _sk([
			[0.0, Vector3.ONE], [0.7, Vector3(1.22, 0.8, 1.22)], [1.0, Vector3(1.26, 0.3, 1.26)],
		]),
		"birth_color": Color(0.49803925, 0.6509804, 0.8117648, 1),
		"color_keys": _ck([0.0, 0.3, 0.45, 0.7, 1.0], [
			Color(0, 0.027451, 0.129412, 1), Color(0.101961, 0.733333, 1, 1),
			Color(0, 0.145098, 0.552941, 1), Color(0.498039, 0, 0.623529, 1),
			Color(0.168627, 0, 0, 0),
		]),
		"pass": 0, "capacity": 16,
	}


func _energy_arrival() -> Dictionary:
	## Concat birthScale0 over emitter age; scale_keys remain the separate particle-age scale0.
	return {
		"name": "EnergyArrival",
		"mesh": MESH + "ryze_base_r_energyring.json",
		"texture": TEX + "ryze_base_z_energylines.png",
		"uv_offset": Vector2(1.0, 0.0),
		"blend": 4, "single": true, "burst": 1, "emit_first": true,
		"life": 1.1, "emitter_life": 2.95, "emit_delay": 2.85,
		"spawn": Vector3(0, 100, 0),
		"rot0": Vector3(0, -90, 0),
		"drag": Vector3(5, 2, 5),
		"scale": Vector3(2.7, 8, 2.7),
		"birth_scale_keys": _sk([
			[0.0, Vector3(2.7, 8, 2.7)], [0.3, Vector3(2.16, 8, 2.16)],
			[1.0, Vector3(1.89, 8, 1.89)],
		]),
		"scale_keys": _sk([
			[0.0, Vector3(0.5, 1, 0.5)], [0.2, Vector3.ONE],
			[0.7, Vector3(1.22, 1, 1.22)], [1.0, Vector3(1.26, 1, 1.26)],
		]),
		"birth_color": Color(0, 0.43137258, 0.8117648, 1),
		"color_keys": _ck([0.0, 0.45, 1.0], [
			Color(1, 1, 1, 1), Color(0, 0.137255, 0.364706, 1), Color(0.054902, 0, 0.168627, 0),
		]),
		"pass": 0, "capacity": 2,
	}


func _ground_shadow_pre() -> Dictionary:
	var f := _flex(0.005)
	return {
		"name": "groundShadowPre",
		"texture": TEX + "ryze_base_z_softglow2.png",
		"blend": 1, "flat": true, "bound": true, "single": true, "burst": 1, "emit_first": true,
		"life": 3.5, "emitter_life": 2.0,
		"rot_rand": Vector2(0, 360),
		"scale": Vector3(270, 270, 0) * f,
		"uniform_scale": true,
		"scale_keys": [Vector3(0.5, 2, 2), Vector3(0.8, 2, 2)],
		"birth_color": Color(0, 0.13725491, 0.34901962, 0.6313726),
		"color_keys": _ck([0.0, 0.5, 1.0], [
			Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0),
		]),
		"pass": -10, "capacity": 2,
	}


func _ground_shadow_end() -> Dictionary:
	var f := _flex(0.005)
	return {
		"name": "groundShadow",
		"texture": TEX + "ryze_base_r_portalshadow.png",
		"blend": 1, "flat": true, "bound": true, "single": true, "burst": 1, "emit_first": true,
		"life": 0.6, "emitter_life": 2.925, "emit_delay": 2.825,
		"rot_rand": Vector2(0, 360),
		"scale": Vector3(190, 190, 0) * f,
		"uniform_scale": true,
		"scale_keys": [
			Vector3(0, 0.5, 0.5), Vector3(0.3, 1.7, 1.7), Vector3(0.5, 2, 2), Vector3(0.8, 2, 2),
		],
		"birth_color": Color(0, 0.19607845, 0.43921572, 0.6313726),
		"color_keys": _ck([0.0, 0.7, 1.0], [
			Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0),
		]),
		"pass": -10, "capacity": 2,
	}


func _edge_end() -> Dictionary:
	var f := _flex(0.005)
	return {
		"name": "Edge",
		"mesh": MESH + "ryze_base_r_portal_edge.json",
		"texture": TEX + "ryze_base_r_portalsolidedge.png",
		"mult_texture": TEX + "ryze_base_r_edgemult.png",
		"mult_scroll": Vector2(0.7, -0.7),
		"tex_div": Vector2(1, 2),
		"uv_offset": Vector2(1.0, 0.0),
		"blend": 4, "bound": true, "single": true, "burst": 3, "emit_first": true,
		"life": 0.6, "emitter_life": 4.825, "emit_delay": 2.825,
		"spawn": Vector3(0, 10, 0),
		"rot0": Vector3(0, 1, 0),
		"rot_vel": Vector3(0, -400, 0),
		"scale": _mesh_scale(Vector3(2.5, 0, 2.5) * f),
		"scale_keys": _sk([
			[0.0, Vector3(1.3, 0.5, 1.2)], [0.3, Vector3(1.8, 1.7, 1.8)],
			[0.5, Vector3(2, 2, 2)], [0.8, Vector3(2.1, 2, 2.1)],
		]),
		"color_keys": _ck([0.0, 0.4, 0.8, 1.0], [
			Color(1, 1, 1, 1), Color(0.690196, 0.831373, 1, 1),
			Color(0, 0.094118, 0.27451, 0.635294), Color(0, 0.007843, 0.043137, 1),
		]),
		"pass": 0, "capacity": 6,
	}


func _gather_sparks() -> Dictionary:
	return {
		"name": "GatherSparks",
		"texture": TEX + "ryze_base_z_brightspark.png",
		"blend": 4, "flat": true, "bound": true, "local_vel": true, "emit_first": true,
		"rate": 100.0, "emitter_life": 2.65,
		"life": 0.5,
		"alpha_ref": 0.0784313725490196,
		"spawn": _league(400, 0, 0),
		"spawn_rand_min": _league(0.5, 0.5, 1),
		"spawn_rand_max": _league(1, 1, 1),
		"ring_angle": Vector2(-360, 0),
		"vel": _league(-100, 100, 0),
		"drag": _drag(Vector3(2, 2, 2)),
		"scale": Vector3(60, 50, 0),
		"scale_keys": [Vector3(0, 0, 0), Vector3(0.3, 1, 1), Vector3(1, 0, 0)],
		"birth_color": Color(0.5294118, 0.8588236, 1, 1),
		"color_keys": _ck([0.0, 0.5, 1.0], [
			Color(1, 1, 1, 1), Color(0.133333, 0.72549, 1, 1), Color(1, 1, 1, 0),
		]),
		"pass": 10, "capacity": 128,
	}


func _wisps_end() -> Dictionary:
	var f := _flex(0.005)
	return {
		"name": "Wisps",
		"texture": TEX + "ryze_base_r_telewarning_wisps.png",
		"tex_div": Vector2(2, 2), "frames": 4, "random_frame": true,
		"blend": 4, "orient": 1, "bound": true, "local_vel": true, "emit_first": true,
		"rate": 315.0, "emitter_life": 0.2, "emit_delay": 2.8,
		"life": 0.4,
		"spawn": _league(4.0 * f, 0, -25),
		"spawn_rand_min": _league(-1, 0.5, 1),
		"spawn_rand_max": _league(1, 1, 1),
		"ring_angle": Vector2(-360, 0),
		"vel": _league(0, 1800, 0),
		"vel_rand_min": _league(1, 0.3, 1), "vel_rand_max": _league(1, 1, 1),
		"drag": _drag(Vector3(2, 3, 2)),
		"scale": Vector3(25, 25, 0),
		"scale_rand_table_x": [Vector2(0, 2), Vector2(0.5, 1), Vector2(0.501, -1), Vector2(1, -2)],
		"scale_rand_table_y": [Vector2(0, 3), Vector2(0.5, 1), Vector2(0.501, -1), Vector2(1, -3)],
		"scale_keys": [Vector3(0, 0.2, 0.1), Vector3(0.3, 2, 1), Vector3(1, 5, 2)],
		"birth_color": Color(1, 1, 1, 0.6313726),
		"color_keys": _ck([0.0, 0.2, 0.5, 1.0], [
			Color(1, 1, 1, 0), Color(0, 0.376471, 0.729412, 1),
			Color(0.082353, 0, 0.352941, 1), Color(0.007843, 0, 0.152941, 0),
		]),
		"opacity": 0.45,
		"pass": 1, "capacity": 160,
	}


func _flash_burst(enemy: bool) -> Dictionary:
	## One long-lived flash: early pop + arrival pulse near life 0.92 (~2.8 s).
	return {
		"name": "FlashBurst1" if enemy else "FlashBurst",
		"texture": TEX + "ryze_base_z_flare-omnimax.png",
		"blend": 4, "orient": 0, "bound": true, "single": true, "burst": 1, "emit_first": true,
		"life": 3.025, "emitter_life": 1.5,
		"scale": Vector3(200 if enemy else 300, 200 if enemy else 300, 0),
		"uniform_scale": true,
		"scale_keys": [
			Vector3(0, 0, 0), Vector3(0.025, 1.3, 1.3), Vector3(0.05, 0.25, 0.25),
			Vector3(0.2, 1, 1), Vector3(0.8, 0.4, 0.4), Vector3(0.91, 0.1, 0.1),
			Vector3(0.92, 1.5, 1.5), Vector3(0.97, 0.4, 0.4), Vector3(1, 0, 0),
		],
		"birth_color": Color(0.654902, 0.85098046, 1, 1),
		"color_keys": _ck([0.0, 0.9, 1.0], [
			Color(0, 0.345098, 0.8, 1), Color(0.811765, 0.984314, 1, 1), Color(1, 1, 1, 1),
		]),
		"pass": 20, "capacity": 2,
	}


func _mote_burst_end() -> Dictionary:
	return {
		"name": "MoteBurst",
		"texture": TEX + "ryze_base_z_brightspark.png",
		"blend": 4, "orient": 2, "bound": true, "local_vel": true, "emit_first": true,
		"rate": 30.0, "emitter_life": 0.3, "emit_delay": 2.8,
		"life": 0.3,
		"spawn": _league(10, 600, 0),
		"spawn_rand_min": _league(1, -0.2, 1),
		"spawn_rand_max": _league(1, 1, 1),
		"ring_angle": Vector2(-360, 0),
		"vel": _league(-40, 1200, 0),
		"vel_rand_min": _league(1, 0.3, 1), "vel_rand_max": _league(1, 1, 1),
		"drag": _drag(Vector3(1, 3, 1)),
		"scale": Vector3(90, 90, 0), "uniform_scale": true,
		"scale_keys": [
			Vector3(0, 0, 1), Vector3(0.1, 0.4, 1), Vector3(0.3, 0.8, 1),
			Vector3(0.4, 0.4, 1), Vector3(1, 0, 1),
		],
		"birth_color": Color(0.86666673, 0.9568628, 1, 1),
		"opacity": 0.45,
		"color_keys": _ck([0.0, 0.4, 1.0], [
			Color(0.607843, 0.843137, 1, 1), Color(0.592157, 0.878431, 1, 1),
			Color(0.784314, 0, 1, 0),
		]),
		"pass": 10, "capacity": 48,
	}


# --- Interrupted ---

func _flash_open_interrupt() -> Dictionary:
	return {
		"name": "FlashOpen_Interrupt",
		"texture": TEX + "ryze_base_z_flare-omnimax.png",
		"blend": 4, "orient": 0, "bound": true, "single": true, "burst": 1, "emit_first": true,
		"life": 0.3, "emitter_life": 0.5,
		"scale": Vector3(500, 500, 0), "uniform_scale": true,
		"scale_keys": [Vector3(0, 0, 0), Vector3(0.2, 1, 1), Vector3(1, 0, 0)],
		"color_keys": _ck([0.0, 0.9, 1.0], [
			Color(1, 1, 1, 1), Color(0.67451, 0.898039, 1, 1), Color(1, 0, 0.984314, 1),
		]),
		"pass": 20, "capacity": 2,
	}


func _motes_gather_interrupt() -> Dictionary:
	return {
		"name": "MotesGather_Interrupt",
		"texture": TEX + "ryze_base_z_brightspark.png",
		"blend": 4, "flat": true, "bound": true, "local_vel": true,
		"single": true, "burst": 20, "emit_first": true,
		"life": 0.4, "emitter_life": 0.2,
		"offset": _league(0, 10, 0),
		"ring_angle": Vector2(-360, 0),
		"vel": _league(-2000, 400, 0),
		"vel_rand_min": _league(0.5, 1, 1), "vel_rand_max": _league(1, 1, 1),
		"drag": _drag(Vector3(4, 4, 4)),
		"spin": -300.0,
		"scale": Vector3(20, 70, 0),
		"scale_keys": [
			Vector3(0, 0.5, 0.5), Vector3(0.3, 1.7, 1.7), Vector3(0.5, 2, 2),
			Vector3(0.8, 2, 2), Vector3(0.9, 2.3, 2.3), Vector3(1, 0, 0),
		],
		"color_keys": _ck([0.0, 0.5, 1.0], [
			Color(1, 1, 1, 1), Color(0.133333, 0.72549, 1, 1), Color(1, 1, 1, 0),
		]),
		"pass": 10, "capacity": 24,
	}
