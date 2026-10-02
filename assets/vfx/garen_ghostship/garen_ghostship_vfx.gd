extends Node3D
## Presentation only: the controller owns the locked target, travel time and hit resolution.
## AnimationPlayer uses a one-second normalized flight clip; speed_scale maps it to cast travel time.

const BODY_SHADER = preload("res://assets/vfx/garen_ghostship/ghostship_body.gdshader")
const SHELL_SHADER = preload("res://assets/vfx/garen_ghostship/ghostship_shell.gdshader")
const PARTICLE_SHADER = preload("res://assets/vfx/garen_ghostship/ghostship_water.gdshader")
const ALBEDO = preload("res://assets/vfx/garen_ghostship/textures/albedo_128.png")
const NORMAL_TEX = preload("res://assets/vfx/garen_ghostship/textures/normal_128.png")
const SPLASH = preload("res://assets/vfx/garen_ghostship/textures/water_fan_generated.png")
const DROPLET = preload("res://assets/vfx/ryze_replicas/textures/ryze_base_z_softglow2.png")
const MIST = preload("res://assets/Starter_Vfx/assets/common/tex_smoke_01.png")
const SURFACE_SHADER = preload("res://assets/vfx/garen_ghostship/ghostship_surface.gdshader")
const SHIP_SCALE := 5.8
## Whole-effect slow motion; flight duration itself comes from CombatDatabase.
const PRESENTATION_SPEED := 0.8

## Key this property in flight to edit acceleration without changing the locked destination.
@export_range(0.0, 1.0) var flight_progress := 0.0
## Visual run-up distance, independent of caster distance and gameplay range.
@export_range(4.0, 30.0, 0.5) var charge_distance := 12.0
@onready var motion: Node3D = $Motion
@onready var ship_mesh: Node3D = $Motion/ShipMesh
@onready var ghost_shell: Node3D = $Motion/GhostShell
@onready var fragments: Node3D = $Motion/CrashFragments
@onready var animator: AnimationPlayer = $AnimationPlayer
@onready var launch: CPUParticles3D = $Wake/LaunchSplash
@onready var landing: CPUParticles3D = $Wake/LandingSplash
@onready var wake_particles: CPUParticles3D = $Wake/FoamWake
@onready var mist: CPUParticles3D = $Wake/MistWake
@onready var trail: CPUParticles3D = $Trail/EnergyTrail
@onready var stern: Node3D = $Trail/Stern
@onready var spiral: MultiMeshInstance3D = $Trail/SpiralSmoke
@onready var splash: CPUParticles3D = $Impact/Splash
@onready var impact_mist: CPUParticles3D = $Impact/MistBurst
@onready var droplets: CPUParticles3D = $Impact/Droplets
@onready var surface_wave: MeshInstance3D = $Impact/SurfaceWave
@onready var light: OmniLight3D = $Light

var _materials: Array[ShaderMaterial] = []
var _start := Vector3.ZERO
var _target := Vector3.ZERO
var _duration := 0.0
var _impact_time := -1.0
var _flying := false
var _spiral_started := false
var _landed := false
var _fragment_velocities: Array[Vector3] = []
var _fragment_spins: Array[Vector3] = []
var _fragment_materials: Array[ShaderMaterial] = []

func _ready() -> void:
	ship_mesh.scale = Vector3.ONE * SHIP_SCALE
	ghost_shell.scale = Vector3.ONE * SHIP_SCALE * 1.02
	fragments.scale = ship_mesh.scale
	_build_materials(ship_mesh, BODY_SHADER)
	_build_materials(ghost_shell, SHELL_SHADER)
	_build_fragments()
	_configure(launch, 8, 0.72, 2.5, 5.5, 0.7, 1.5, Color(0.35, 0.83, 1.0, 0.55), false, true)
	_configure(landing, 14, 0.75, 2.8, 5.4, 0.7, 1.4, Color(0.4, 0.83, 1.0, 0.48), false, true)
	_configure(wake_particles, 16, 0.62, 0.3, 1.2, 0.45, 1.0, Color(0.28, 0.7, 0.94, 0.23), false, false)
	_configure(mist, 16, 0.85, 0.2, 0.7, 0.7, 1.4, Color(0.2, 0.6, 0.8, 0.16), true, false)
	_configure(trail, 24, 0.5, 0.25, 0.8, 0.25, 0.65, Color(0.15, 0.65, 1.0, 0.24), true, false)
	_configure(splash, 9, 0.86, 3.5, 6.5, 1.1, 2.0, Color(0.55, 0.9, 1.0, 0.62), false, true)
	_configure(impact_mist, 18, 1.0, 0.5, 2.3, 1.1, 2.4, Color(0.3, 0.66, 0.82, 0.19), true, true)
	_configure(droplets, 36, 0.7, 4.0, 8.5, 0.05, 0.13, Color(0.55, 0.93, 1.0, 0.75), false, true)
	spiral.configure(_spiral_spec())
	spiral.follow = stern
	fragments.visible = false
	light.light_energy = 0.0
	var plane := QuadMesh.new()
	plane.size = Vector2(11.0, 11.0)
	surface_wave.mesh = plane
	var wave_material := ShaderMaterial.new()
	wave_material.shader = SURFACE_SHADER
	surface_wave.material_override = wave_material

## Derives the emergence point backwards from the locked world target along the supplied facing.
## Caster distance never shortens this visual run-up; duration and hit resolution belong to combat runtime.
func play_flight(to_position: Vector3, duration: float, direction: float) -> void:
	var facing := signf(direction) if direction != 0.0 else 1.0
	rotation.y = PI * 0.5 * facing
	var from_position := to_position - Vector3(facing * charge_distance, 0.0, 0.0)
	_start = from_position + Vector3.UP * 0.42
	_target = to_position + Vector3.UP * 0.42
	_duration = maxf(duration, 0.01)
	global_position = _start
	for material in _materials:
		material.set_shader_parameter("ground_height", from_position.y)
		material.set_shader_parameter("forward_sign", facing)
	launch.top_level = true
	launch.global_position = from_position + Vector3.UP * 0.12
	launch.restart()
	landing.top_level = true
	_flying = true
	animator.speed_scale = 1.0 / _duration
	animator.play("flight")
	animator.advance(0.0)

## Arrival breaks the hull at the waterline; fragments settle below it before the late dissolve.
## The controller owns arrival timing and damage; sinking is presentation only.
func trigger_impact() -> void:
	if _impact_time >= 0.0:
		return
	animator.stop(true)
	_flying = false
	flight_progress = 1.0
	global_position = _target
	## Retain the last wave pose when breaking into sections, avoiding a level snap.
	wake_particles.emitting = false
	mist.emitting = false
	trail.emitting = false
	spiral.stop_emit()
	ship_mesh.visible = false
	ghost_shell.visible = false
	fragments.visible = true
	for material in _fragment_materials:
		material.set_shader_parameter("ground_height", _target.y - 0.42)
		material.set_shader_parameter("tail_fade_strength", 0.0)
	splash.restart()
	droplets.restart()
	_impact_time = 0.0
	light.visible = true
	light.light_energy = 1.8

func _process(delta: float) -> void:
	if _flying:
		global_position = _start.lerp(_target, flight_progress)
		## The first water landing precedes the wake; the cruise never becomes a target-bound arc.
		if not _landed and animator.current_animation_position >= 0.37:
			_landed = true
			landing.global_position = global_position + global_basis * Vector3(0.0, -0.28, -1.7)
			landing.restart()
		var active := _landed and flight_progress < 0.98
		wake_particles.emitting = active
		mist.emitting = active
		trail.emitting = active
		wake_particles.global_position = global_position + Vector3(0.0, -0.385, 0.0)
		mist.global_position = wake_particles.global_position
		var heading := global_basis.z.normalized()
		var side := heading.cross(Vector3.UP).normalized()
		var up := side.cross(heading).normalized()
		stern.global_transform = Transform3D(Basis(side, heading, up), motion.global_transform * Vector3(0.0, 0.65, -3.9))
		trail.global_position = stern.global_position
		if active and not _spiral_started:
			_spiral_started = true
			spiral.begin()
		elif not active and _spiral_started:
			spiral.stop_emit()
	if _impact_time < 0.0:
		return
	var before := _impact_time
	delta *= PRESENTATION_SPEED
	_impact_time += delta
	if before < 0.08 and _impact_time >= 0.08:
		impact_mist.restart()
	var wave_material := surface_wave.material_override as ShaderMaterial
	wave_material.set_shader_parameter("radius", lerpf(0.1, 0.95, 1.0 - pow(1.0 - clampf(_impact_time / 0.6, 0.0, 1.0), 2.0)))
	wave_material.set_shader_parameter("opacity", 0.5 * (1.0 - smoothstep(0.0, 0.6, _impact_time)))
	light.light_energy = 1.8 * pow(maxf(1.0 - _impact_time / 0.22, 0.0), 2.0)
	## Sink the wreck below the waterline while its sections drift apart slowly.
	fragments.position.y = -4.6 * smoothstep(0.08, 2.25, _impact_time)
	for i in fragments.get_child_count():
		var piece := fragments.get_child(i) as MeshInstance3D
		_fragment_velocities[i].x *= exp(-delta * 1.8)
		_fragment_velocities[i].z *= exp(-delta * 1.8)
		piece.position += _fragment_velocities[i] * delta
		piece.rotation += _fragment_spins[i] * delta
		_fragment_materials[i].set_shader_parameter("dissolve_amount", smoothstep(0.95, 2.35, _impact_time))
	if _impact_time > 2.6:
		queue_free()

func _build_materials(model_root: Node, shader: Shader) -> void:
	for node in model_root.find_children("*", "MeshInstance3D", true, false):
		var material := _body_material(shader)
		node.material_override = material
		_materials.append(material)

func _body_material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	if shader == BODY_SHADER:
		material.set_shader_parameter("albedo_texture", ALBEDO)
		material.set_shader_parameter("normal_texture", NORMAL_TEX)
	return material

## Face clusters reuse compact vertex arrays rather than duplicating the complete ship mesh per fragment.
func _build_fragments() -> void:
	for source in ship_mesh.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = source.mesh
		for surface in mesh.get_surface_count():
			var data := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
			var uvs: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
			var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				for i in vertices.size():
					indices.append(i)
			var buckets: Array = []
			for i in 12:
				buckets.append([])
			for face in range(0, indices.size(), 3):
				var center := (vertices[indices[face]] + vertices[indices[face + 1]] + vertices[indices[face + 2]]) / 3.0
				var bucket := clampi(int((center.z + 0.72) / 0.24), 0, 2) * 4 + (2 if center.y > 0.12 else 0) + (1 if center.x > 0.0 else 0)
				buckets[bucket].append_array([indices[face], indices[face + 1], indices[face + 2]])
			for bucket in buckets:
				if bucket.is_empty():
					continue
				var remap := {}
				var packed_vertices := PackedVector3Array()
				var packed_normals := PackedVector3Array()
				var packed_uvs := PackedVector2Array()
				var packed_indices := PackedInt32Array()
				var center := Vector3.ZERO
				for index in bucket:
					if not remap.has(index):
						remap[index] = packed_vertices.size()
						packed_vertices.append(vertices[index])
						packed_normals.append(normals[index])
						packed_uvs.append(uvs[index])
						center += vertices[index]
					packed_indices.append(remap[index])
				center /= float(packed_vertices.size())
				for i in packed_vertices.size():
					packed_vertices[i] -= center
				var arrays := []
				arrays.resize(Mesh.ARRAY_MAX)
				arrays[Mesh.ARRAY_VERTEX] = packed_vertices
				arrays[Mesh.ARRAY_NORMAL] = packed_normals
				arrays[Mesh.ARRAY_TEX_UV] = packed_uvs
				arrays[Mesh.ARRAY_INDEX] = packed_indices
				var chunk := ArrayMesh.new()
				chunk.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				var piece := MeshInstance3D.new()
				piece.mesh = chunk
				var material := _body_material(BODY_SHADER)
				piece.material_override = material
				fragments.add_child(piece)
				var relative: Transform3D = ship_mesh.global_transform.affine_inverse() * source.global_transform
				piece.transform = relative * Transform3D(Basis.IDENTITY, center)
				_fragment_materials.append(material)
				var outward := Vector3(center.x * 1.0, -0.035 - absf(center.y) * 0.04, (center.z + 0.35) * 0.5 + 0.03)
				_fragment_velocities.append(outward)
				_fragment_spins.append(Vector3(center.z * 0.35, center.x * 0.3, center.x * 0.65))

func _configure(particles: CPUParticles3D, count: int, lifetime: float, speed_min: float, speed_max: float, size_min: float, size_max: float, tint: Color, smoky: bool, burst: bool) -> void:
	particles.speed_scale = PRESENTATION_SPEED
	particles.amount = count
	particles.lifetime = lifetime
	particles.one_shot = burst
	particles.explosiveness = 1.0 if burst else 0.0
	particles.randomness = 0.3
	particles.local_coords = false
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.65 if burst else 0.4
	particles.direction = Vector3.UP
	particles.spread = 72.0 if burst else 100.0
	particles.gravity = Vector3(0.0, -7.0 if burst and not smoky else 0.15, 0.0)
	particles.initial_velocity_min = speed_min
	particles.initial_velocity_max = speed_max
	particles.angular_velocity_min = -40.0
	particles.angular_velocity_max = 40.0
	particles.angle_min = -180.0 if smoky else -55.0
	particles.angle_max = 180.0 if smoky else 55.0
	particles.scale_amount_min = size_min
	particles.scale_amount_max = size_max
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.32))
	curve.add_point(Vector2(0.18, 0.85))
	curve.add_point(Vector2(1.0, 1.0 if smoky else 0.55))
	particles.scale_amount_curve = curve
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.12, 0.55, 1.0])
	gradient.colors = PackedColorArray([Color(tint, 0.0), tint, Color(tint, tint.a * 0.65), Color(tint, 0.0)])
	particles.color_ramp = gradient
	var material := ShaderMaterial.new()
	material.shader = PARTICLE_SHADER
	material.set_shader_parameter("sprite_texture", DROPLET if particles == droplets else (MIST if smoky else SPLASH))
	material.set_shader_parameter("luminance_alpha", smoky or particles == droplets)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.8, 1.5) if smoky else Vector2(1.4, 2.2)
	quad.material = material
	particles.mesh = quad
	particles.emitting = false


## Reuses Ryze Q spinning_trail geometry, texture and emitter at stern scale.
## Follow local Y is travel direction and Z is up, matching the Ryze mesh emitter contract.
## Unbound rings stay where born; impact stops emission and lets existing rings fade.
func _spiral_spec() -> Dictionary:
	return {
		"name": "ship_spiral_smoke",
		"mesh": "res://assets/vfx/ryze_replicas/meshes/ryze_base_q_mis_ring.json",
		"texture": "res://assets/vfx/ryze_replicas/textures/ryze_base_q_mis_ring.png",
		"blend": 1, "rate": 18.0 * PRESENTATION_SPEED, "life": 0.65 / PRESENTATION_SPEED, "capacity": 16,
		"emit_first": true, "spawn": Vector3.ZERO,
		"rot0": Vector3(90, 1, 1),
		"rot0_rand_min": Vector3(1, 1, 0), "rot0_rand_max": Vector3(1, 1, 360),
		"rot_vel": Vector3(0, 0, 400 * PRESENTATION_SPEED),
		"scale": Vector3(0.38, 0.38, 0.45),
		"scale_keys": [[0.0, Vector3(1.8, 1.8, 1.8)], [0.2, Vector3(2.4, 2.1, 2.8)], [1.0, Vector3(3.0, 2.8, 3.6)]],
		"color_keys": [
			{"t": 0.0, "c": Color(0.2, 0.6, 0.9, 0.0)},
			{"t": 0.14, "c": Color(0.3, 0.78, 1.0, 0.48)},
			{"t": 0.55, "c": Color(0.12, 0.48, 0.72, 0.26)},
			{"t": 1.0, "c": Color(0.1, 0.28, 0.48, 0.0)}],
		"edge_fade": 0.18, "alpha_ref": 0.0, "pass": 0,
	}
