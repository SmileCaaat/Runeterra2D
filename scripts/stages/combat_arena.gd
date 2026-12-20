extends Node3D

const STAGE_LAYOUT_CATALOG := preload("res://scripts/stages/stage_layout_catalog.gd")

@export var stage_profile_id: StringName = &"open_training"
@export var stage_display_name := "训练场"

@export_group("Side view")
## Follow in the arena plane. Jumps, hit reactions and model animation
## never change the lens angle or drive camera elevation.
@export var follow_focus := true
@export var center_dead_zone := Vector2(1.2, 0.8)
@export_range(1.0, 20.0) var follow_speed := 6.5

var active_stage_profile: Dictionary = {}
var _pan_limit := Vector2.ZERO
var _focus_limit := Vector2.ZERO

@onready var _rig: Node3D = $CameraRig
@onready var _hud: CombatHUD = $BattleHUD
@onready var _camera: Camera3D = $CameraRig/DNFCamera
@onready var _focus_ring: MeshInstance3D = $Markers/FocusRing
@onready var _pointer: Label3D = $Markers/FocusRing/Pointer
@onready var _pivot: Vector3 = $Markers/CameraFocus.position
@onready var _orbit_radius := _camera.position.distance_to(_pivot)
@onready var _default_fov := _camera.fov
@onready var _default_transform := _camera.transform


func _ready() -> void:
	var presentation := get_node("/root/AwakeningCutIn") as AwakeningCutInManager
	presentation.reset_encounter()
	# Let the director decide whether an in-progress line can finish on the report.
	tree_exiting.connect(presentation.reset_encounter.bind(true), CONNECT_ONE_SHOT)
	var profiles: Dictionary = STAGE_LAYOUT_CATALOG.load_profiles()
	active_stage_profile = profiles.get(stage_profile_id, {})
	if active_stage_profile.is_empty():
		push_error("Missing stage layout profile: %s" % stage_profile_id)
		set_process(false)
		return
	var extent := Vector2(active_stage_profile.world_length, active_stage_profile.playable_depth)
	var deck := $World/Ground/GroundMesh.mesh as BoxMesh
	if deck == null or not Vector2(deck.size.x, deck.size.z).is_equal_approx(extent):
		push_error("GroundMesh must match the authored layout profile: %s" % stage_profile_id)
		set_process(false)
		return
	_apply_stage_collision_dimensions(active_stage_profile)
	_hud.framing_changed.connect(_adjust_camera)
	_hud.framing_reset_requested.connect(_restore_camera)
	RenderingServer.frame_pre_draw.connect(_sync_late_movement)
	_focus_limit = Vector2.ONE * float(active_stage_profile.safe_edge_margin)
	_pan_limit = extent * 0.5 - _focus_limit
	var paving := $World/Ground/GroundMesh.material_override as ShaderMaterial
	if paving == null:
		push_error("Training ground requires a paving material")
	else:
		_hud.grid_visibility_changed.connect(func(enabled: bool) -> void:
			paving.set_shader_parameter(&"show_grid", enabled)
		)
	set_meta(&"stage_display_name", stage_display_name)
	set_meta(&"stage_profile_id", stage_profile_id)


## Orbit the authored focus. Zoom changes only the lens, so positional
## audio does not get louder when players inspect an animation up close.
func _adjust_camera(pitch: float, yaw: float, zoom: float) -> void:
	var axes := Basis.from_euler(Vector3(deg_to_rad(-pitch), deg_to_rad(yaw), 0.0))
	_camera.transform = Transform3D(axes, _pivot + axes.z * _orbit_radius)
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(_default_fov * 0.5)) / zoom))


## Keep the current follow position. Restore the authored lens and local
## transform directly so even a fractional angle survives the slider steps.
func _restore_camera() -> void:
	_camera.transform = _default_transform
	_camera.fov = _default_fov


func _process(delta: float) -> void:
	_track_focus(_hud.get_selected_hero(), delta)


## SceneTreeTimer can finish a warp after both the stage and HUD processed.
## Correct this frame before it is drawn, without advancing smoothing twice.
func _sync_late_movement() -> void:
	if not is_inside_tree() or not can_process() or not is_processing():
		return
	var hero := _hud.get_selected_hero()
	if not is_instance_valid(hero) or hero.is_queued_for_deletion():
		_focus_ring.visible = false
		return
	var offset := hero.global_position - _focus_ring.global_position
	if is_zero_approx(offset.x) and is_zero_approx(offset.z):
		return
	_track_focus(hero, 0.0)
	_focus_ring.force_update_transform()
	_pointer.force_update_transform()
	_camera.force_update_transform()
	_hud.sync_combat_camera()


## Keep the selected hero in view in AUTO and MANUAL. A switch or warp
## across the arena first cuts to the safe margin, then eases into place.
func _track_focus(hero: HeroInstance, delta: float) -> void:
	var selected := is_instance_valid(hero) and not hero.is_queued_for_deletion() and hero.is_visible_in_tree()
	var has_focus := follow_focus and selected
	_focus_ring.visible = selected and hero.call("is_targetable")
	var focus := Vector2.ZERO
	if selected:
		var local := to_local(hero.global_position)
		_focus_ring.position = Vector3(local.x, 0.04, local.z)
		if has_focus:
			focus = Vector2(local.x, local.z)
	var zone := center_dead_zone.clamp(Vector2.ZERO, _focus_limit)
	var target := focus - focus.clamp(-zone, zone)
	var previous := Vector2(_rig.position.x, _rig.position.z)
	var pan := previous.lerp(target.clamp(-_pan_limit, _pan_limit), 1.0 - exp(-follow_speed * delta))
	if has_focus:
		pan = pan.clamp(focus - _focus_limit, focus + _focus_limit)
	pan = pan.clamp(-_pan_limit, _pan_limit)
	_rig.position = Vector3(pan.x, 0.0, pan.y)


func _apply_stage_collision_dimensions(profile: Dictionary) -> void:
	var world_length := float(profile.world_length)
	var playable_depth := float(profile.playable_depth)

	var ground_shape := $World/Ground/GroundCollision.shape as BoxShape3D
	ground_shape.size = Vector3(world_length, 0.5, playable_depth)

	$World/Architecture/BackWall.position = Vector3(0.0, 1.5, -playable_depth * 0.5)
	$World/StageBounds/FrontLimit.position = Vector3(0.0, 1.5, playable_depth * 0.5)
	$World/Architecture/LeftWall.position = Vector3(-world_length * 0.5, 1.5, 0.0)
	$World/StageBounds/RightLimit.position = Vector3(world_length * 0.5, 1.5, 0.0)

	($World/Architecture/BackWall/BackWallCollision.shape as BoxShape3D).size = Vector3(world_length, 3.0, 0.3)
	($World/StageBounds/FrontLimit/FrontCollision.shape as BoxShape3D).size = Vector3(world_length, 3.0, 0.3)
	($World/Architecture/LeftWall/LeftWallCollision.shape as BoxShape3D).size = Vector3(0.3, 3.0, playable_depth)
	($World/StageBounds/RightLimit/RightCollision.shape as BoxShape3D).size = Vector3(0.3, 3.0, playable_depth)
