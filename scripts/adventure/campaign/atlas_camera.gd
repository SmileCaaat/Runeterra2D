class_name AtlasCamera
extends Node3D

## A continuous world lens. The zoomed-out camera looks almost straight down,
## while a party close-up looks across hillsides toward the next valley.
const GEO := OverlandRoutes.TERRAIN
const MIN_RANGE := 21.0
const MAX_RANGE := 434.0
var focus := Vector2(-117,-25)
var distance := 76.0
var desired := 76.0
var politics := false
var atlas := 0.0
var _flight := false
var _destination := Vector2.ZERO
var _aim := Vector2.ZERO
var _pin := Vector2.ZERO
var _pinned := false
var _sun := Vector3.ONE
var _sky := Vector3.ONE
var _hour := 8.0

@onready var lens: Camera3D = $Camera
@onready var _air: Environment = $Atmosphere.environment
@onready var _floor: ShaderMaterial = $Land.material_override
@onready var _materials: Array[ShaderMaterial] = [
	$Land.material_override, $Sites/Settlements.material_override, $Pines.material_override
]


func _ready() -> void:
	_place()
	_illuminate()


## Turn a screen click into coordinates on the actual relief. Bisect a bracket
## around the base plane, staying on the visible side of the highest ridge.
func point_at(screen: Vector2) -> Vector2:
	var from := lens.project_ray_origin(screen)
	var ray := lens.project_ray_normal(screen)
	var t1 := maxf(0,(from.y-34.0)/maxf(.03,-ray.y))
	var t2 := from.y/maxf(.03,-ray.y)
	for iteration in 15:
		var t := (t1+t2)*.5
		var sample := from+ray*t
		var level := GEO.height_at(Vector2(sample.x,sample.z))
		if sample.y>level:
			t1=t
		else:
			t2=t
	var hit := from+ray*t2
	return Vector2(hit.x,hit.z)


## Anchor the zoom at the cursor until the user pans or follows a party.
func zoom(screen: Vector2, steps: float) -> void:
	_flight = false
	_pin = screen
	_aim = point_at(screen)
	_pinned = true
	desired = clampf(desired*pow(1.21,steps),MIN_RANGE,MAX_RANGE)


func pan(world_delta: Vector2) -> void:
	_flight = false
	_pinned = false
	focus += world_delta
	_place()


## Jump to a ledger item or the player's current coordinates. Returning from
## town reuses the last range; focusing an atlas marker restores a local view.
func center(where: Vector2, span: float) -> void:
	_flight = false
	_pinned = false
	focus = where
	distance = clampf(span,MIN_RANGE,MAX_RANGE)
	desired = distance
	_place()


## Glide from the world chart to a named place without changing any party.
## A new wheel or pan gesture cancels this immediately.
func fly_to(where: Vector2, span: float) -> void:
	_pinned = false
	_flight = true
	_destination = where
	desired = clampf(span,MIN_RANGE,MAX_RANGE)


## Player following yields to a chart-to-region transition.
func is_flying() -> bool:
	return _flight


## Advance the camera independently of the fixed world simulation.
func update_view(delta: float, hour: float) -> void:
	_hour = hour
	if _flight:
		var blend:=1.0-exp(-delta*6.5)
		focus=focus.lerp(_destination,blend)
		distance=lerpf(distance,desired,blend)
		if absf(distance-desired)<.25:
			center(_destination,desired)
		else:
			_place()
	elif absf(distance-desired)>.025:
		distance = lerpf(distance,desired,1.-exp(-12.*delta))
		_place()
		if _pinned:
			focus += _aim-point_at(_pin)
			_place()
	else:
		_pinned = false
	_illuminate()


func _place() -> void:
	atlas = smoothstep(125.0,323.0,distance)
	var leash := Vector2(205,137)*clampf(1.17-distance/376.,0.,1.)
	focus = focus.clamp(-leash,leash)
	var pitch := deg_to_rad(38.0+23.0*smoothstep(18.,115.,distance)+24.0*atlas)
	var ground := clampf(GEO.height_at(focus),0.,8.)
	var level := lerpf(ground,2.58,smoothstep(23.,65.,distance))
	lens.position = Vector3(focus.x, level+distance*sin(pitch), focus.y+distance*cos(pitch))
	lens.rotation.x = -pitch
	lens.fov = lerpf(40.,43.,atlas)
	lens.near = maxf(.32,distance*.031)
	_air.fog_depth_begin = distance*.979
	_air.fog_depth_end = distance*1.63
	_air.fog_density = .79*(1.0-atlas)
	$Sun.directional_shadow_max_distance = distance*1.72
	$Sun.shadow_enabled = distance<184.0


func _illuminate() -> void:
	var daylight := smoothstep(-.39,.19,sin((_hour-6.0)*PI/12.0))
	var warmth := sin(PI*daylight)
	_sun = Vector3(.49,.57,.708).lerp(Vector3.ONE,daylight)
	_sky = Vector3(.63,.719,.914).lerp(Vector3.ONE,daylight)
	_sun += Vector3(.16,-.054,-.145)*warmth
	var time_yaw := -.205-.975*cos((_hour-7.)*PI/12.)
	$Sun.rotation = Vector3(-.711-.28*maxf(0.,sin((_hour-6.)*PI/12.)),time_yaw,0.)
	_air.fog_light_color = Color(.172,.268,.36).lerp(Color(.63,.766,.805),daylight)
	_air.ambient_light_energy = lerpf(.27,.59,daylight)
	for paint: ShaderMaterial in _materials:
		paint.set_shader_parameter("atlas",atlas)
		paint.set_shader_parameter("sky_light",_sky)
		paint.set_shader_parameter("sun_light",_sun)
	var sea := $Water.material_override as ShaderMaterial
	sea.set_shader_parameter("atlas",atlas)
	sea.set_shader_parameter("sky_light",_sky)
	_floor.set_shader_parameter("politics",lerpf(.73,1.,atlas) if politics else 0.)
	$Pines.visible = atlas<.65
	$Woods.visible = atlas<.65
	$Rocks.visible = atlas<.65
	$Sites.visible = atlas<.72
