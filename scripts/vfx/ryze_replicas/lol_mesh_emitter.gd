extends MultiMeshInstance3D

## One League VfxPrimitiveMesh emitter. Same interface as lol_emitter.gd.
## The mesh comes from tools/vfx_import/scb_mesh.py JSON (League units, League axes).
## Scales, offsets, velocities, rotations and their keys in the spec stay in
## League axis order (Y up); they are converted to the follow node's local frame
## (Z up) here. Rotations are League Euler degrees applied X, then Y, then Z, and
## mirrored into our frame (League is left-handed).

const UNIT := 0.01
const _SWAP := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))

var spec: Dictionary = {}
var follow: Node3D

var _parts: Array = []
var _age := 0.0
var _acc := 0.0
var _emitting := false

static var _mesh_cache := {}

## League ArbitraryQuad: one League unit square in the XY plane, facing +Z, v = 0 at the top.
const _QUAD := {
	"positions": [[-0.5, 0.5, 0.0], [0.5, 0.5, 0.0], [0.5, -0.5, 0.0], [-0.5, -0.5, 0.0]],
	"faces": [
		{"indices": [0, 1, 2], "uvs": [[0.0, 0.0], [1.0, 0.0], [1.0, 1.0]]},
		{"indices": [0, 2, 3], "uvs": [[0.0, 0.0], [1.0, 1.0], [0.0, 1.0]]},
	],
}


func configure(s: Dictionary) -> void:
	spec = s
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _load_mesh(str(spec["mesh"]))
	mm.instance_count = maxi(int(spec.get("capacity", 4)), 1)
	mm.visible_instance_count = 0
	multimesh = mm
	material_override = _make_material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 8.0


func begin() -> void:
	_parts.clear()
	_age = 0.0
	_acc = 1.0 if bool(spec.get("emit_first", false)) else 0.0
	_emitting = true
	_upload()


func stop_emit() -> void:
	_emitting = false


func kill() -> void:
	_emitting = false
	_parts.clear()
	_upload()


func _process(delta: float) -> void:
	if not _emitting and _parts.is_empty():
		return
	_age += delta
	var active := _age - float(spec.get("emit_delay", 0.0))
	var emitter_life := float(spec.get("emitter_life", -1.0))
	if _emitting and active >= 0.0:
		if bool(spec.get("single", false)):
			for _i in maxi(int(spec.get("burst", 1)), 1):
				_push(_birth())
			_emitting = false
		elif emitter_life > 0.0 and active >= emitter_life:
			_emitting = false
		else:
			_acc += float(spec.get("rate", 0.0)) * delta
			while _acc >= 1.0:
				_acc -= 1.0
				_push(_birth())
	var alive: Array = []
	for p in _parts:
		p["age"] = float(p["age"]) + delta
		if float(p["age"]) >= float(p["life"]):
			continue
		var u := float(p["age"]) / maxf(float(p["life"]), 0.0001)
		p["euler"] = (p["euler"] as Vector3) + _rot_vel(p, u) * delta
		var vel: Vector3 = p["vel"]
		if vel != Vector3.ZERO:
			var drag := _league(spec.get("drag", Vector3.ZERO))
			vel = Vector3(vel.x * exp(-drag.x * delta), vel.y * exp(-drag.y * delta), vel.z * exp(-drag.z * delta))
			p["vel"] = vel
			p["local"] = (p["local"] as Vector3) + vel * UNIT * delta
		alive.append(p)
	_parts = alive
	_upload()


func _birth() -> Dictionary:
	var local := _league(_rand_table("spawn", "spawn_rand", Vector3.ZERO))
	var vel := _league(_rand_table("vel", "vel_rand", Vector3.ZERO))
	if spec.has("ring_angle"):
		var span: Vector2 = spec["ring_angle"]
		var ring := deg_to_rad(randf_range(span.x, span.y))
		local = local.rotated(Vector3(0, 0, 1), ring)
		vel = vel.rotated(Vector3(0, 0, 1), ring)
	var cell := Vector2.ZERO
	var frames := maxi(int(spec.get("frames", 1)), 1)
	if frames > 1:
		var cols := maxi(int((spec.get("tex_div", Vector2.ONE) as Vector2).x), 1)
		var frame := randi() % frames if bool(spec.get("random_frame", false)) else int(spec.get("start_frame", 0))
		cell = Vector2(frame % cols, floorf(float(frame) / cols))
	var life := float(spec.get("life", 1.0))
	var life_rand: Vector2 = spec.get("life_rand", Vector2.ONE)
	var rot_rand: Vector2 = spec.get("rot_rand", Vector2.ZERO)
	var euler := _rand_table("rot0", "rot0_rand", Vector3.ZERO)
	euler.y += randf_range(rot_rand.x, rot_rand.y)
	var particle_scale := _rand_table("scale", "scale_rand", Vector3.ONE)
	var birth_scale_keys: Array = spec.get("birth_scale_keys", [])
	if not birth_scale_keys.is_empty():
		var emitter_life := maxf(float(spec.get("emitter_life", 1.0)), 0.0001)
		var age_scale := _sample_vec3(birth_scale_keys, clampf(_age / emitter_life, 0.0, 1.0))
		var base_scale: Vector3 = spec.get("scale", Vector3.ONE)
		particle_scale *= Vector3(
			age_scale.x / base_scale.x if absf(base_scale.x) > 0.0001 else 1.0,
			age_scale.y / base_scale.y if absf(base_scale.y) > 0.0001 else 1.0,
			age_scale.z / base_scale.z if absf(base_scale.z) > 0.0001 else 1.0
		)
	var scroll: Vector2 = spec.get("uv_scroll", Vector2.ZERO)
	var scroll_min: Vector2 = spec.get("uv_scroll_rand_min", Vector2.ONE)
	var scroll_max: Vector2 = spec.get("uv_scroll_rand_max", Vector2.ONE)
	return {
		"local": local * UNIT,
		"frame": Transform3D(_basis(), _origin()),
		"age": 0.0,
		"life": life * randf_range(life_rand.x, life_rand.y),
		"scale": particle_scale,
		"euler": euler,
		"rot_vel": _rand_table("rot_vel", "rot_vel_rand", Vector3.ZERO),
		"vel": vel,
		"cell": cell,
		"scroll": Vector2(scroll.x * randf_range(scroll_min.x, scroll_max.x), scroll.y * randf_range(scroll_min.y, scroll_max.y)),
	}


func _push(part: Dictionary) -> void:
	while multimesh != null and _parts.size() >= multimesh.instance_count:
		_parts.pop_front()
	_parts.append(part)


func _upload() -> void:
	if multimesh == null:
		return
	var bound := bool(spec.get("bound", false))
	var inverse_transform := global_transform.affine_inverse()
	for i in _parts.size():
		var p: Dictionary = _parts[i]
		var u := clampf(float(p["age"]) / maxf(float(p["life"]), 0.0001), 0.0, 1.0)
		var frame: Transform3D = Transform3D(_basis(), _origin()) if bound else p["frame"]
		var s: Vector3 = (p["scale"] as Vector3) * _sample_vec3(spec.get("scale_keys", []), u)
		s = Vector3(_nonzero(s.x), _nonzero(s.y), _nonzero(s.z))
		var local := _rotation(p["euler"]) * Basis.from_scale(_league(s))
		var world_transform := Transform3D(frame.basis * local, frame * (p["local"] as Vector3))
		multimesh.set_instance_transform(i, inverse_transform * world_transform)
		var tint := _sample_color(u)
		if spec.has("ramp_down"):
			var hold := float(spec["ramp_down"])
			var x := u + float(spec.get("ramp_offset", 0.0))
			tint.a *= clampf((1.0 - x) / maxf(1.0 - hold, 0.0001), 0.0, 1.0)
		multimesh.set_instance_color(i, tint)
		var offset: Vector2 = spec.get("uv_offset", Vector2.ZERO)
		var uv_offset := offset + (p["cell"] as Vector2) + (p["scroll"] as Vector2) * float(p["age"])
		var mult_scroll: Vector2 = spec.get("mult_scroll", Vector2.ZERO)
		var mult_uv_offset: Vector2 = spec.get("mult_uv_offset", Vector2.ZERO)
		var mult_offset := mult_uv_offset + mult_scroll * float(p["age"])
		multimesh.set_instance_custom_data(i, Color(uv_offset.x, uv_offset.y, mult_offset.x, mult_offset.y))
	multimesh.visible_instance_count = _parts.size()
	visible = not _parts.is_empty()


func _make_material() -> ShaderMaterial:
	var blend := int(spec.get("blend", 4))
	var shader_path := "res://scripts/vfx/ryze_replicas/shaders/lol_mesh_add.gdshader"
	if bool(spec.get("screen_warp", false)):
		shader_path = "res://scripts/vfx/ryze_replicas/shaders/lol_mesh_warp.gdshader"
	elif blend == 1:
		shader_path = "res://scripts/vfx/ryze_replicas/shaders/lol_mesh_alpha.gdshader"
	elif blend == 5:
		shader_path = "res://scripts/vfx/ryze_replicas/shaders/lol_mesh_premul.gdshader"
	var mat := ShaderMaterial.new()
	mat.shader = load(shader_path)
	mat.set_shader_parameter("atlas", load(str(spec["texture"])))
	mat.set_shader_parameter("tex_div", spec.get("tex_div", Vector2.ONE))
	mat.set_shader_parameter("warp_strength", float(spec.get("warp_strength", 0.012)))
	mat.set_shader_parameter("warp_glow", float(spec.get("warp_glow", 0.28)))
	if bool(spec.get("screen_warp", false)):
		var gradient_start: Color = spec.get("gradient_start", Color.WHITE)
		var gradient_end: Color = spec.get("gradient_end", Color.WHITE)
		mat.set_shader_parameter("edge_fade_start", float(spec.get("edge_fade_start", 0.0)))
		mat.set_shader_parameter("edge_fade_end", float(spec.get("edge_fade_end", 0.0)))
		mat.set_shader_parameter("edge_fade_width", float(spec.get("edge_fade_width", 0.0)))
		mat.set_shader_parameter("opacity", float(spec.get("opacity", 1.0)))
		mat.set_shader_parameter("use_gradient", 1.0 if bool(spec.get("use_gradient", false)) else 0.0)
		mat.set_shader_parameter("gradient_start", Vector3(gradient_start.r, gradient_start.g, gradient_start.b))
		mat.set_shader_parameter("gradient_end", Vector3(gradient_end.r, gradient_end.g, gradient_end.b))
	mat.set_shader_parameter("clamp_uv", 1.0 if bool(spec.get("clamp_uv", false)) else 0.0)
	mat.set_shader_parameter("alpha_ref", float(spec.get("alpha_ref", 0.0)))
	mat.set_shader_parameter("edge_fade", float(spec.get("edge_fade", 0.0)))
	mat.set_shader_parameter("edge_fade_x", float(spec.get("edge_fade_x", 0.0)))
	mat.set_shader_parameter("opacity", float(spec.get("opacity", 1.0)))
	mat.set_shader_parameter("head_color", spec.get("head_color", Color(0, 0, 0, 0)))
	if spec.has("mult_texture"):
		mat.set_shader_parameter("mult_tex", load(str(spec["mult_texture"])))
		mat.set_shader_parameter("use_mult", 1.0)
	mat.render_priority = clampi(int(spec.get("pass", 0)), Material.RENDER_PRIORITY_MIN, Material.RENDER_PRIORITY_MAX)
	return mat


static func _load_mesh(path: String) -> ArrayMesh:
	if _mesh_cache.has(path):
		return _mesh_cache[path]
	var data: Dictionary = _QUAD if path == "quad" else JSON.parse_string(FileAccess.get_file_as_string(path))
	var positions: Array = data["positions"]
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	for face in data["faces"]:
		var ids: Array = face["indices"]
		var face_uvs: Array = face["uvs"]
		for corner in 3:
			var src: Array = positions[int(ids[corner])]
			verts.append(_league(Vector3(float(src[0]), float(src[1]), float(src[2]))) * UNIT)
			var uv: Array = face_uvs[corner]
			uvs.append(Vector2(float(uv[0]), float(uv[1])))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var built := ArrayMesh.new()
	built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh_cache[path] = built
	return built


static func _league(v: Vector3) -> Vector3:
	return Vector3(v.x, v.z, v.y)


static func _rotation(euler: Vector3) -> Basis:
	var r := Basis(Vector3(0, 0, 1), deg_to_rad(euler.z)) \
		* Basis(Vector3(0, 1, 0), deg_to_rad(euler.y)) \
		* Basis(Vector3(1, 0, 0), deg_to_rad(euler.x))
	return _SWAP * r * _SWAP


static func _nonzero(v: float) -> float:
	return v if absf(v) > 0.0001 else 0.0001


## Degrees per second, League axes. rot_vel_keys: Array of [t, Vector3].
func _rot_vel(p: Dictionary, u: float) -> Vector3:
	var base: Vector3 = p["rot_vel"]
	base.y += float(spec.get("spin", 0.0))
	var keys: Array = spec.get("rot_vel_keys", [])
	return base if keys.is_empty() else _sample_vec3(keys, u)


func _origin() -> Vector3:
	return follow.global_position if follow else global_position


func _basis() -> Basis:
	return follow.global_transform.basis if follow else global_transform.basis


func _rand_table(base_key: String, rand_key: String, fallback: Vector3) -> Vector3:
	var base: Vector3 = spec.get(base_key, fallback)
	var mn: Vector3 = spec.get(rand_key + "_min", Vector3.ONE)
	var mx: Vector3 = spec.get(rand_key + "_max", Vector3.ONE)
	return Vector3(base.x * randf_range(mn.x, mx.x), base.y * randf_range(mn.y, mx.y), base.z * randf_range(mn.z, mx.z))


## scale_keys: Array of [t, Vector3 in League axis order].
func _sample_vec3(keys: Array, u: float) -> Vector3:
	if keys.is_empty():
		return Vector3.ONE
	var prev: Array = keys[0]
	if u <= float(prev[0]):
		return prev[1]
	for i in range(1, keys.size()):
		var nxt: Array = keys[i]
		if u <= float(nxt[0]):
			var t := (u - float(prev[0])) / maxf(float(nxt[0]) - float(prev[0]), 0.0001)
			return (prev[1] as Vector3).lerp(nxt[1], t)
		prev = nxt
	return prev[1]


func _sample_color(u: float) -> Color:
	var birth: Color = spec.get("birth_color", Color.WHITE)
	var keys: Array = spec.get("color_keys", [])
	if keys.is_empty():
		return birth
	var prev: Dictionary = keys[0]
	var sampled: Color = prev["c"]
	if u > float(prev["t"]):
		for i in range(1, keys.size()):
			var nxt: Dictionary = keys[i]
			if u <= float(nxt["t"]):
				var span := maxf(float(nxt["t"]) - float(prev["t"]), 0.0001)
				sampled = (prev["c"] as Color).lerp(nxt["c"], (u - float(prev["t"])) / span)
				break
			prev = nxt
			sampled = nxt["c"]
	return Color(birth.r * sampled.r, birth.g * sampled.g, birth.b * sampled.b, birth.a * sampled.a)
