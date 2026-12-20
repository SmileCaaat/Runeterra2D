extends MultiMeshInstance3D

## One League VfxEmitterDefinitionData, driven in meters.
## 100 League units = 1 meter. Textures stay full atlases; the shader cuts texDiv.

const UNIT := 0.01

var spec: Dictionary = {}
var follow: Node3D

var _parts: Array = []
var _age := 0.0
var _acc := 0.0
var _emitting := false
var _trail_from := Vector3.ZERO
var _trail_has := false


func configure(s: Dictionary) -> void:
	spec = s
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mm.mesh = quad
	mm.instance_count = int(spec.get("capacity", 32))
	multimesh = mm
	material_override = _make_material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 8.0
	visible = false


func begin() -> void:
	_parts.clear()
	_age = 0.0
	_acc = 1.0 if bool(spec.get("emit_first", false)) else 0.0
	_emitting = true
	_trail_has = false
	visible = true
	if bool(spec.get("single", false)) and float(spec.get("emit_delay", 0.0)) <= 0.0:
		var count := maxi(int(spec.get("burst", 1)), 1)
		for _i in count:
			_parts.append(_birth())
		_emitting = false
	_upload()


func stop_emit() -> void:
	_emitting = false


func kill() -> void:
	_emitting = false
	_parts.clear()
	visible = false
	_upload()


func _process(delta: float) -> void:
	if not _emitting and _parts.is_empty():
		return
	_age += delta
	var delay := float(spec.get("emit_delay", 0.0))
	var active := _age - delay
	var emitter_life := float(spec.get("emitter_life", -1.0))
	if _emitting and emitter_life > 0.0 and active >= emitter_life:
		_emitting = false
	elif _emitting and active >= 0.0 and bool(spec.get("single", false)):
		var count := maxi(int(spec.get("burst", 1)), 1)
		for _i in count:
			_push(_birth())
		_emitting = false
	elif _emitting and active >= 0.0 and not bool(spec.get("single", false)):
		var step := float(spec.get("trail_step", 0.0))
		if step > 0.0:
			_emit_trail(step * UNIT)
		else:
			_acc += float(spec.get("rate", 0.0)) * delta
			while _acc >= 1.0:
				_acc -= 1.0
				_push(_birth())
	var alive: Array = []
	for p in _parts:
		p["age"] = float(p["age"]) + delta
		var life := float(p["life"])
		if life > 0.0 and float(p["age"]) >= life:
			continue
		var u := 0.0 if life <= 0.0 else float(p["age"]) / life
		p["rot"] = float(p["rot"]) + _spin(u) * delta
		if bool(p["bound"]):
			var face := _basis()
			if bool(spec.get("local_vel", false)):
				var drag := float(spec.get("drag", 0.0))
				var vel: Vector3 = p["vel"]
				if drag > 0.0:
					vel *= exp(-drag * delta)
				p["vel"] = vel
				p["local"] = (p["local"] as Vector3) + vel * delta
				var world_vel := face * vel
				var orient := float(spec.get("orient", 0.0))
				if orient >= 0.5 and orient < 1.5 and world_vel.length_squared() > 0.0001:
					p["axis"] = world_vel.normalized()
				else:
					p["axis"] = face.y
			else:
				p["axis"] = face.y
			p["pos"] = _origin() + (face * (p["local"] as Vector3))
		else:
			var drag := float(spec.get("drag", 0.0))
			var vel: Vector3 = p["vel"]
			if drag > 0.0:
				vel *= exp(-drag * delta)
			p["vel"] = vel
			p["pos"] = (p["pos"] as Vector3) + vel * delta
		alive.append(p)
	_parts = alive
	if _parts.is_empty() and not _emitting:
		visible = false
	_upload()


func _birth() -> Dictionary:
	var emitter_basis := _basis()
	var local := _vec3("offset")
	if spec.has("spawn"):
		local += _rand_vec_table("spawn", "spawn_rand")
	else:
		local += _rand_vec("offset_rand")
	var vel_league := _rand_vec_table("vel", "vel_rand")
	var ring := _ring_angle()
	if ring != 0.0:
		local = local.rotated(Vector3(0, 0, 1), ring)
		vel_league = vel_league.rotated(Vector3(0, 0, 1), ring)
	local *= UNIT
	var local_vel := bool(spec.get("local_vel", false))
	var life := float(spec.get("life", 1.0))
	var life_rand: Vector2 = spec.get("life_rand", Vector2.ONE)
	if life > 0.0:
		life *= randf_range(life_rand.x, life_rand.y)
	var base_scale: Vector3 = spec.get("scale", Vector3.ONE)
	var scale_rand: Vector3 = spec.get("scale_rand_min", Vector3.ONE)
	var scale_rand_max: Vector3 = spec.get("scale_rand_max", Vector3.ONE)
	var rx := _sample_scale_probability(spec.get("scale_rand_table_x", []), randf_range(scale_rand.x, scale_rand_max.x))
	var ry := _sample_scale_probability(spec.get("scale_rand_table_y", []), randf_range(scale_rand.y, scale_rand_max.y))
	var sx := base_scale.x * rx
	var sy := base_scale.y * (rx if bool(spec.get("uniform_scale", false)) else ry)
	var frames := maxi(int(spec.get("frames", 1)), 1)
	var frame := int(spec.get("start_frame", 0))
	if bool(spec.get("random_frame", false)):
		frame = randi() % frames
	var bound := bool(spec.get("bound", false))
	var rot_rand: Vector2 = spec.get("rot_rand", Vector2.ZERO)
	var pos := _origin() + emitter_basis * local
	var axis := emitter_basis * vel_league
	if axis.length_squared() < 0.0001:
		axis = emitter_basis.y
	return {
		"pos": pos,
		"local": local,
		"vel": vel_league * UNIT if local_vel else emitter_basis * vel_league * UNIT,
		"axis": axis.normalized(),
		"age": 0.0,
		"life": life,
		"bound": bound,
		"sx": sx,
		"sy": sy,
		"frame": float(frame),
		"rot": randf_range(rot_rand.x, rot_rand.y),
	}


func _emit_trail(step_m: float) -> void:
	if step_m <= 0.001:
		return
	var head := _origin() + _basis() * (_vec3("offset") * UNIT)
	if not _trail_has:
		_trail_from = head
		_trail_has = true
		_push(_open_segment(head, _basis().y, 0.001, 0.001))
		return
	var remain := head - _trail_from
	var guard := 0
	while remain.length() >= step_m and guard < 8:
		guard += 1
		var dir := remain.normalized()
		_close_open_segment(_trail_from + dir * (step_m * 0.5), dir, step_m, 1.0)
		_trail_from += dir * step_m
		remain = head - _trail_from
		var bit := remain.length()
		_push(_open_segment(_trail_from + remain * 0.5, dir if bit > 0.001 else dir, maxf(bit, 0.001), clampf(bit / step_m, 0.001, 1.0)))
	if remain.length() < step_m:
		var dir2 := remain.normalized() if remain.length() > 0.001 else _basis().y
		var dist := remain.length()
		_close_open_segment(_trail_from + dir2 * (dist * 0.5), dir2, dist, clampf(dist / step_m, 0.001, 1.0))


func _open_segment(center: Vector3, dir: Vector3, length_m: float, uv: float) -> Dictionary:
	var part := _birth()
	part["pos"] = center
	part["axis"] = dir
	part["bound"] = false
	part["vel"] = Vector3.ZERO
	part["sy"] = length_m / UNIT
	part["uv_scale"] = uv
	part["trail_open"] = true
	return part


func _close_open_segment(center: Vector3, dir: Vector3, length_m: float, uv: float) -> void:
	for i in range(_parts.size() - 1, -1, -1):
		var part: Dictionary = _parts[i]
		if not bool(part.get("trail_open", false)):
			continue
		part["pos"] = center
		part["axis"] = dir
		part["sy"] = maxf(length_m, 0.001) / UNIT
		part["uv_scale"] = uv
		part["trail_open"] = length_m < float(spec.get("trail_step", 1.0)) * UNIT - 0.001
		return


func _push(part: Dictionary) -> void:
	var cap := int(spec.get("capacity", 32))
	while _parts.size() >= cap:
		_parts.pop_front()
	_parts.append(part)


func _upload() -> void:
	var mm := multimesh
	if mm == null:
		return
	var count := mm.instance_count
	for i in count:
		if i >= _parts.size():
			mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -50, 0)))
			continue
		var p: Dictionary = _parts[i]
		var life := float(p["life"])
		var u := 0.0 if life <= 0.0 else clampf(float(p["age"]) / life, 0.0, 1.0)
		var curve := _sample_xy(spec.get("scale_keys", []), u, Vector2.ONE)
		var rot_z := float(spec.get("rot_z", 0.0))
		var width := float(p["sx"]) * curve.x * UNIT
		var length := float(p["sy"]) * curve.y * UNIT
		if absf(rot_z) > 45.0:
			var swap := width
			width = length
			length = swap
		var tint := _sample_color(u)
		tint.a *= float(spec.get("opacity", 1.0))
		if spec.has("ramp_down"):
			tint.a *= _ramp(u)
		var axis: Vector3 = p["axis"]
		if bool(spec.get("flat", false)):
			axis = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(float(p["rot"])))
		elif bool(spec.get("upright", false)):
			axis = Vector3.UP
		if axis.length_squared() < 0.0001:
			axis = Vector3.UP
		axis = axis.normalized()
		var x := axis.cross(Vector3.FORWARD)
		if x.length_squared() < 0.0001:
			x = Vector3.RIGHT
		x = x.normalized()
		var z := x.cross(axis).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(x, axis, z), p["pos"]))
		mm.set_instance_color(i, tint)
		mm.set_instance_custom_data(i, Color(float(p["frame"]), width, length, float(p.get("uv_scale", 0.0))))


func _make_material() -> ShaderMaterial:
	var blend := int(spec.get("blend", 4))
	var shader_path := "res://scripts/vfx/ryze_replicas/shaders/lol_particle_add.gdshader"
	if blend == 1:
		shader_path = "res://scripts/vfx/ryze_replicas/shaders/lol_particle_alpha.gdshader"
	elif blend == 2:
		shader_path = "res://scripts/vfx/ryze_replicas/shaders/lol_particle_sub.gdshader"
	elif blend == 5:
		shader_path = "res://scripts/vfx/ryze_replicas/shaders/lol_particle_premul.gdshader"
	var orient := float(spec.get("orient", 0))
	if bool(spec.get("flat", false)):
		orient = 2.0
	elif bool(spec.get("upright", false)):
		orient = 1.0
	var mat := ShaderMaterial.new()
	mat.shader = load(shader_path)
	mat.set_shader_parameter("atlas", load(str(spec["texture"])))
	mat.set_shader_parameter("tex_div", spec.get("tex_div", Vector2.ONE))
	mat.set_shader_parameter("orient_mode", orient)
	mat.set_shader_parameter("uv_swap", float(spec.get("uv_swap", 0.0)))
	mat.set_shader_parameter("uv_flip_v", float(spec.get("uv_flip_v", 0.0)))
	mat.set_shader_parameter("alpha_ref", float(spec.get("alpha_ref", 0.0)))
	mat.set_shader_parameter("alpha_from_luminance", 1.0 if bool(spec.get("alpha_from_luminance", false)) else 0.0)
	if blend == 1:
		mat.set_shader_parameter("radial_softness", float(spec.get("radial_softness", 0.0)))
		mat.set_shader_parameter("radial_color_strength", float(spec.get("radial_color_strength", 0.0)))
		mat.set_shader_parameter("radial_inner_color", spec.get("radial_inner_color", Color.WHITE))
		mat.set_shader_parameter("radial_outer_color", spec.get("radial_outer_color", Color.WHITE))
	mat.render_priority = clampi(int(spec.get("pass", 0)), Material.RENDER_PRIORITY_MIN, Material.RENDER_PRIORITY_MAX)
	return mat


## Degrees per second around the up axis. spin_keys are Vector2(t, deg_per_sec).
func _spin(u: float) -> float:
	var keys: Array = spec.get("spin_keys", [])
	if keys.is_empty():
		return float(spec.get("spin", 0.0))
	var prev: Vector2 = keys[0]
	if u <= prev.x:
		return prev.y
	for i in range(1, keys.size()):
		var nxt: Vector2 = keys[i]
		if u <= nxt.x:
			return lerpf(prev.y, nxt.y, (u - prev.x) / maxf(nxt.x - prev.x, 0.0001))
		prev = nxt
	return prev.y


## colorLookUp on a common_color-rampdown texture, sampled by lifetime:
## ramp_down is the hold point where the ramp starts falling, ramp_offset shifts the lookup.
func _ramp(u: float) -> float:
	var hold := float(spec.get("ramp_down", 0.0))
	var x := u + float(spec.get("ramp_offset", 0.0))
	return clampf((1.0 - x) / maxf(1.0 - hold, 0.0001), 0.0, 1.0)


## Radians about local up. ring_angle is a random span; ring_sweep walks from x to y over emitter_life.
func _ring_angle() -> float:
	if spec.has("ring_sweep"):
		var sweep: Vector2 = spec["ring_sweep"]
		var emitter_life := float(spec.get("emitter_life", -1.0))
		var t := 0.0
		if emitter_life > 0.0:
			t = clampf((_age - float(spec.get("emit_delay", 0.0))) / emitter_life, 0.0, 1.0)
		return deg_to_rad(lerpf(sweep.x, sweep.y, t))
	if spec.has("ring_angle"):
		var span: Vector2 = spec["ring_angle"]
		return deg_to_rad(randf_range(span.x, span.y))
	return 0.0


func _origin() -> Vector3:
	if follow:
		return follow.global_position
	return global_position


func _basis() -> Basis:
	if follow:
		return follow.global_transform.basis
	return global_transform.basis


func _vec3(key: String) -> Vector3:
	return spec.get(key, Vector3.ZERO)


func _rand_vec(key: String) -> Vector3:
	var span: Vector3 = spec.get(key, Vector3.ZERO)
	return Vector3(randf_range(-span.x, span.x), randf_range(-span.y, span.y), randf_range(-span.z, span.z))


func _rand_vec_table(base_key: String, rand_key: String) -> Vector3:
	var base: Vector3 = spec.get(base_key, Vector3.ZERO)
	var mn: Vector3 = spec.get(rand_key + "_min", Vector3.ONE)
	var mx: Vector3 = spec.get(rand_key + "_max", Vector3.ONE)
	return Vector3(
		base.x * randf_range(mn.x, mx.x),
		base.y * randf_range(mn.y, mx.y),
		base.z * randf_range(mn.z, mx.z)
	)


func _sample_xy(keys: Array, u: float, fallback: Vector2) -> Vector2:
	if keys.is_empty():
		return fallback
	var prev: Vector3 = keys[0]
	if u <= prev.x:
		return Vector2(prev.y, prev.z)
	for i in range(1, keys.size()):
		var nxt: Vector3 = keys[i]
		if u <= nxt.x:
			var span := maxf(nxt.x - prev.x, 0.0001)
			var t := (u - prev.x) / span
			var v := prev.lerp(nxt, t)
			return Vector2(v.y, v.z)
		prev = nxt
	return Vector2(prev.y, prev.z)


## Sample a Concat probability table encoded as [time, value] Vector2 pairs.
## The sampled value multiplies birthScale for each particle.
func _sample_scale_probability(keys: Array, fallback: float) -> float:
	if keys.is_empty():
		return fallback
	var u := randf()
	var prev: Vector2 = keys[0]
	if u <= prev.x:
		return prev.y
	for i in range(1, keys.size()):
		var nxt: Vector2 = keys[i]
		if u <= nxt.x:
			var t := (u - prev.x) / maxf(nxt.x - prev.x, 0.0001)
			return lerpf(prev.y, nxt.y, t)
		prev = nxt
	return prev.y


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
