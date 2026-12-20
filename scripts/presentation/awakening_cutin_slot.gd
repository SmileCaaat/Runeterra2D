class_name AwakeningCutInSlot
extends Control

const CutInLook = preload("res://scripts/presentation/awakening_cutin_look.gd")

signal playback_finished(slot: AwakeningCutInSlot)

@onready var panel: ColorRect = $Panel
@onready var name_label: Label = $NameLabel
@onready var subtitle_label: Label = $SubtitleLabel

var current_profile: AwakeningCutInProfileDefinition
var request_sequence := 0
var look_overrides: Dictionary = {}
var _material: ShaderMaterial
var right_side := false
var _playback: Tween
var _layout_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = panel.material.duplicate() as ShaderMaterial
	panel.material = _material
	resized.connect(_update_panel_aspect)
	visible = false
	_update_panel_aspect()


## The side of the frame can differ from the team when a third ally overflows.
## Mirroring changes the wipe and frame only. Never flip the source portrait.
func present(profile: AwakeningCutInProfileDefinition, layout: Rect2, right: bool,
		enemy: bool, sequence: int, still: bool) -> bool:
	stop_immediately()
	if not _apply_profile(profile):
		return false
	right_side = right
	current_profile = profile
	request_sequence = sequence
	_material.set_shader_parameter(&"mirror_mask", 1.0 if right else 0.0)
	_material.set_shader_parameter(&"enemy", enemy)
	name_label.modulate = Color("ffae94") if enemy else Color("99edff")
	apply_layout(layout, false)
	_set_reveal(1.0 if still else 0.0)
	_set_shine(1.0 if still else 0.0)
	visible = true
	if not still:
		_run_lifecycle()
	return true


## Refresh the debug crop without resetting the slot or changing its place in a batch.
func refresh_profile_visuals() -> void:
	if current_profile != null:
		_apply_profile(current_profile)


## Apply the tuning scene's overrides locally. Other portraits keep their authored look.
func set_look_overrides(overrides: Dictionary) -> void:
	look_overrides = overrides.duplicate()
	_apply_look_overrides()


func _apply_look_overrides() -> void:
	var defaults := CutInLook.shader_params()
	for key: String in defaults:
		_material.set_shader_parameter(key, look_overrides.get(key, defaults[key]))


## Layout always starts from a correctly proportioned rect. All four anchors
## interpolate with the same easing to preserve the portrait aspect in motion.
func apply_layout(layout: Rect2, animated := true) -> void:
	if _layout_tween != null and _layout_tween.is_valid():
		_layout_tween.kill()
	if not animated or not visible:
		anchor_left = layout.position.x
		anchor_top = layout.position.y
		anchor_right = layout.end.x
		anchor_bottom = layout.end.y
		offset_left = 0.0
		offset_top = 0.0
		offset_right = 0.0
		offset_bottom = 0.0
		_update_panel_aspect()
		return
	_layout_tween = create_tween().set_parallel(true)
	_layout_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_layout_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_layout_tween.tween_property(self, "anchor_left", layout.position.x, 0.12)
	_layout_tween.tween_property(self, "anchor_top", layout.position.y, 0.12)
	_layout_tween.tween_property(self, "anchor_right", layout.end.x, 0.12)
	_layout_tween.tween_property(self, "anchor_bottom", layout.end.y, 0.12)
	_layout_tween.chain().tween_callback(_update_panel_aspect)


## Cancel both tweens on pool reuse. Neither old property writes nor completion
## callbacks may touch the slot after the next encounter starts.
func stop_immediately() -> void:
	for tween: Tween in [_playback, _layout_tween]:
		if tween != null and tween.is_valid():
			tween.kill()
	visible = false
	current_profile = null
	request_sequence = 0


func _apply_profile(profile: AwakeningCutInProfileDefinition) -> bool:
	var portrait := load(profile.portrait_path) as Texture2D
	if portrait == null:
		push_error("Missing awakening portrait: %s" % profile.portrait_path)
		return false
	var db := CombatData.database()
	var skill := db.get_skill(profile.skill_id) if db != null else null
	var icon := db.get_asset_profile(skill.icon_profile_id) if skill != null else null
	if icon == null or not ResourceLoader.exists(icon.resource_file):
		push_error("Missing awakening skill icon: %s" % profile.skill_id)
		return false
	_material.set_shader_parameter(&"skill_texture", load(icon.resource_file))
	_material.set_shader_parameter(&"portrait_texture", portrait)
	_material.set_shader_parameter(&"theme_color", profile.theme_color)
	_material.set_shader_parameter(&"accent_color", profile.accent_color)
	_material.set_shader_parameter(&"slant", profile.slant)
	_material.set_shader_parameter(&"feather", profile.feather)
	_material.set_shader_parameter(&"portrait_scale", profile.portrait_scale)
	_material.set_shader_parameter(&"portrait_offset", profile.portrait_offset)
	_material.set_shader_parameter(&"image_aspect", float(portrait.get_width()) / portrait.get_height())
	name_label.text = profile.display_name
	subtitle_label.text = profile.subtitle
	_apply_look_overrides()
	return true


func _run_lifecycle() -> void:
	_playback = create_tween()
	_playback.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_playback.tween_method(_set_reveal, 0.0, 1.0, current_profile.enter_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_playback.parallel().tween_method(_set_shine, 0.0, 1.0, current_profile.enter_duration + current_profile.hold_duration * 0.5)
	_playback.tween_interval(current_profile.hold_duration * 0.5)
	_playback.tween_method(_set_reveal, 1.0, 0.0, current_profile.exit_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_playback.tween_callback(_finish)


func _finish() -> void:
	visible = false
	current_profile = null
	request_sequence = 0
	playback_finished.emit(self)


func _set_reveal(value: float) -> void:
	_material.set_shader_parameter(&"reveal", value)
	var alpha := smoothstep(0.64, 1.0, value) * float(look_overrides.get("global_alpha", CutInLook.GLOBAL_ALPHA))
	name_label.modulate.a = alpha
	subtitle_label.modulate.a = alpha


func _set_shine(value: float) -> void:
	_material.set_shader_parameter(&"shine_progress", value)


func _update_panel_aspect() -> void:
	if _material == null or size.y <= 0.0:
		return
	_material.set_shader_parameter(&"panel_aspect", size.x / size.y)
	_fit_title(name_label, 0.044)
	_fit_title(subtitle_label, 0.077)


func _fit_title(label: Label, fraction: float) -> void:
	var font := label.get_theme_font("font")
	var desired := maxi(1, roundi(size.y * fraction))
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, desired).x
	var fitted := clampf(size.x * 0.78 / maxf(width, 1.0), 0.0, 1.0)
	label.add_theme_font_size_override("font_size", maxi(1, floori(desired * fitted)))
