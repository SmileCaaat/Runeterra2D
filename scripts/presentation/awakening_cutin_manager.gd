class_name AwakeningCutInManager
extends CanvasLayer

const CutInLook = preload("res://scripts/presentation/awakening_cutin_look.gd")
const MAX_SLOTS := 4
const BATCH_WINDOW := 0.10
const DARKEN_ALPHA := CutInLook.DARKEN_ALPHA

@onready var darken: ColorRect = $Overlay/BackgroundDarken
@onready var slot_root: Control = $Overlay/Slots
@onready var voice_player: AudioStreamPlayer = $VoicePlayer

var pending_requests: Array[Dictionary] = []
var active_slots: Array[AwakeningCutInSlot] = []
var slots: Array[AwakeningCutInSlot] = []
var batch_remaining := 0.0
var request_sequence := 0
var voice_play_count := 0
var voice_suppressed_count := 0
var rejected_request_count := 0
## Shared panel size scale for 1–4 person layouts (canonical look).
var panel_scale := CutInLook.PANEL_SCALE
var darken_alpha := CutInLook.DARKEN_ALPHA
## Debug harness aliases.
var debug_panel_scale: Vector2:
	get:
		return panel_scale
	set(value):
		panel_scale = value
var debug_darken_alpha: float:
	get:
		return darken_alpha
	set(value):
		darken_alpha = value
var _darken_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"awakening_cutin_manager")
	for child: Node in slot_root.get_children():
		var slot := child as AwakeningCutInSlot
		if slot == null:
			continue
		slots.append(slot)
		slot.playback_finished.connect(_on_slot_finished)
	darken.color.a = 0.0
	darken.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if pending_requests.is_empty():
		return
	batch_remaining -= delta
	if batch_remaining <= 0.0:
		_flush_pending_requests()


func request_skill(skill_id: StringName, context: Dictionary = {}) -> bool:
	var database := CombatData.database()
	if database == null:
		return false
	var profile := database.get_awakening_cutin_profile_for_skill(skill_id)
	if profile == null:
		return false
	return request_cutin(profile, context)


func request_cutin(profile: AwakeningCutInProfileDefinition, context: Dictionary = {}) -> bool:
	if profile == null:
		return false
	request_sequence += 1
	pending_requests.append({
		"profile": profile,
		"context": context.duplicate(),
		"sequence": request_sequence,
	})
	if pending_requests.size() == 1:
		batch_remaining = BATCH_WINDOW
	return true


## Debug/editor helper: show profiles fully revealed with no enter/exit timeline.
func preview_static(profiles: Array[AwakeningCutInProfileDefinition]) -> void:
	for slot: AwakeningCutInSlot in slots:
		slot.stop_immediately()
	active_slots.clear()
	pending_requests.clear()
	batch_remaining = 0.0
	if voice_player.playing:
		voice_player.stop()
	if profiles.is_empty():
		_hide_darken()
		return
	request_sequence = 0
	for profile: AwakeningCutInProfileDefinition in profiles:
		var slot := _next_free_slot()
		if slot == null:
			break
		request_sequence += 1
		active_slots.append(slot)
		slot.show_static_profile(
			profile,
			Rect2(0.0, 0.0, 1.0, 1.0),
			_is_right_entry(profile),
			request_sequence
		)
	_refresh_layouts_immediate()
	_show_darken()


func _refresh_layouts_immediate() -> void:
	active_slots.sort_custom(
		func(a: AwakeningCutInSlot, b: AwakeningCutInSlot) -> bool:
			return a.request_sequence < b.request_sequence
	)
	var count := active_slots.size()
	for index: int in range(count):
		var slot := active_slots[index]
		slot.apply_layout(_layout_rect(index, count, slot.current_profile), false)


func _flush_pending_requests() -> void:
	if pending_requests.is_empty():
		return
	pending_requests.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return int(a["sequence"]) < int(b["sequence"])
	)
	var accepted: Array[Dictionary] = []
	for request: Dictionary in pending_requests:
		var slot := _next_free_slot()
		if slot == null:
			rejected_request_count += 1
			continue
		var profile := request["profile"] as AwakeningCutInProfileDefinition
		active_slots.append(slot)
		accepted.append(request)
		slot.play_profile(profile, Rect2(0.0, 0.0, 1.0, 1.0), _is_right_entry(profile), int(request["sequence"]))
	pending_requests.clear()
	batch_remaining = 0.0
	if accepted.is_empty():
		return
	_refresh_layouts()
	_show_darken()
	_try_play_first_voice(accepted[0])


func _next_free_slot() -> AwakeningCutInSlot:
	for slot: AwakeningCutInSlot in slots:
		if not active_slots.has(slot) and slot.current_profile == null:
			return slot
	return null


func _refresh_layouts() -> void:
	active_slots.sort_custom(
		func(a: AwakeningCutInSlot, b: AwakeningCutInSlot) -> bool:
			return a.request_sequence < b.request_sequence
	)
	var count := active_slots.size()
	for index: int in range(count):
		var slot := active_slots[index]
		slot.apply_layout(_layout_rect(index, count, slot.current_profile), true)


func _layout_rect(index: int, count: int, profile: AwakeningCutInProfileDefinition) -> Rect2:
	var viewport_aspect := slot_root.size.x / maxf(slot_root.size.y, 1.0)
	var aspects := _active_portrait_aspects(count)
	var rect := Rect2(0.02, 0.08, 0.60, 0.84)
	match count:
		1:
			var height := 0.84
			var width := _aspect_width(aspects[0], height, viewport_aspect)
			if width > 0.96:
				height *= 0.96 / width
				width = 0.96
			var x := 0.02 if not _is_right_entry(profile) else 0.98 - width
			rect = Rect2(x, (1.0 - height) * 0.5, width, height)
		2:
			var height := _fit_row_height(aspects, 0.86, 0.94, viewport_aspect)
			var width := _aspect_width(aspects[index], height, viewport_aspect)
			var x := 0.02 if index == 0 else 0.98 - width
			rect = Rect2(x, (1.0 - height) * 0.5, width, height)
		3:
			var height := _fit_row_height(aspects, 0.86, 0.92, viewport_aspect)
			var widths := _aspect_widths(aspects, height, viewport_aspect)
			var total_width := 0.04
			for width_value: float in widths:
				total_width += width_value
			var x := (1.0 - total_width) * 0.5
			for previous_index: int in range(index):
				x += widths[previous_index] + 0.02
			rect = Rect2(x, (1.0 - height) * 0.5, widths[index], height)
		_:
			var row := floori(float(index) / 2.0)
			var pair_start := row * 2
			var row_aspects: Array[float] = [aspects[pair_start], aspects[pair_start + 1]]
			var height := _fit_row_height(row_aspects, 0.43, 0.94, viewport_aspect)
			var width := _aspect_width(aspects[index], height, viewport_aspect)
			var x := 0.02 if index % 2 == 0 else 0.98 - width
			var y := 0.06 if row == 0 else 0.94 - height
			rect = Rect2(x, y, width, height)
	return _scale_debug_rect(rect)


func _active_portrait_aspects(count: int) -> Array[float]:
	var result: Array[float] = []
	for index: int in range(count):
		result.append(CutInLook.PORTRAIT_ASPECT_RATIO)
	return result


func _aspect_width(aspect: float, height: float, viewport_aspect: float) -> float:
	return height * aspect / maxf(viewport_aspect, 0.001)


func _aspect_widths(aspects: Array[float], height: float, viewport_aspect: float) -> Array[float]:
	var widths: Array[float] = []
	for aspect: float in aspects:
		widths.append(_aspect_width(aspect, height, viewport_aspect))
	return widths


func _fit_row_height(aspects: Array[float], preferred_height: float, available_width: float, viewport_aspect: float) -> float:
	var aspect_sum := 0.0
	for aspect: float in aspects:
		aspect_sum += aspect
	var max_height := available_width * viewport_aspect / maxf(aspect_sum, 0.001)
	return minf(preferred_height, max_height)


func _scale_debug_rect(rect: Rect2) -> Rect2:
	if is_equal_approx(panel_scale.x, 1.0) and is_equal_approx(panel_scale.y, 1.0):
		return rect
	var center := rect.get_center()
	var scaled := Vector2(rect.size.x * panel_scale.x, rect.size.y * panel_scale.y)
	return Rect2(center - scaled * 0.5, scaled)


func refresh_active_layouts(animated := false) -> void:
	if animated:
		_refresh_layouts()
	else:
		_refresh_layouts_immediate()


func _is_right_entry(profile: AwakeningCutInProfileDefinition) -> bool:
	return profile != null and profile.faction == "enemy"


func _try_play_first_voice(request: Dictionary) -> void:
	if voice_player.playing:
		voice_suppressed_count += 1
		return
	var profile := request["profile"] as AwakeningCutInProfileDefinition
	if profile.audio_path.is_empty():
		return
	var stream := load(profile.audio_path) as AudioStream
	if stream == null:
		return
	voice_player.stream = stream
	voice_player.volume_db = profile.voice_volume_db
	voice_player.play()
	voice_play_count += 1


func _on_slot_finished(slot: AwakeningCutInSlot) -> void:
	active_slots.erase(slot)
	if active_slots.is_empty():
		_hide_darken()
	else:
		_refresh_layouts()


func _show_darken() -> void:
	_tween_darken(darken_alpha, 0.10)


func _hide_darken() -> void:
	_tween_darken(0.0, 0.12)


func _tween_darken(alpha: float, duration: float) -> void:
	if _darken_tween != null and _darken_tween.is_valid():
		_darken_tween.kill()
	_darken_tween = create_tween()
	_darken_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_darken_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_darken_tween.tween_property(darken, "color:a", alpha, duration)
