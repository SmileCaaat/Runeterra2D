class_name AwakeningCutInManager
extends CanvasLayer

const CutInLook = preload("res://scripts/presentation/awakening_cutin_look.gd")
const MAX_SLOTS := 4
const BATCH_WINDOW := 0.10
## Presentation only. No request delays or modifies the cast that raised it.
enum Frequency { SMART, EVERY, OFF }
const BATCH_GAP := 5.0
const PORTRAIT_REPEAT := 45.0
const VOICE_GAP := 12.0
const VOICE_REPEAT := 90.0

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
var portrait_play_count := 0
var portrait_suppressed_count := 0
var frequency := Frequency.SMART:
	set(value):
		frequency = value
		if is_node_ready() and frequency == Frequency.OFF:
			_clear_output()
var voice_enabled := true:
	set(value):
		voice_enabled = value
		if is_node_ready() and not value:
			voice_player.stop()

var _clock := 0.0
var _next_batch := 0.0
var _next_voice := 0.0
var _portrait_until: Dictionary[String, float] = {}
var _voice_until: Dictionary[StringName, float] = {}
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
	if slots.size() != MAX_SLOTS:
		push_error("AwakeningCutIn requires %d authored portrait slots" % MAX_SLOTS)
		set_process(false)
		return
	darken.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_root.resized.connect(refresh_active_layouts)


func _process(delta: float) -> void:
	if not get_tree().paused:
		_clock += delta
	if pending_requests.is_empty():
		return
	batch_remaining -= delta
	if batch_remaining <= 0.0:
		_flush_pending_requests()


## The autoload survives scene changes. Only a new battle resets repeat protection,
## not selecting a unit, changing the roster, or changing a display preference.
## Preserve a line already being spoken when opening a result screen. No
## pending portrait, delayed voice or combat state survives that transition.
func reset_encounter(finish_voice := false) -> void:
	_clear_output(finish_voice)
	_clock = 0.0
	_next_batch = 0.0
	_next_voice = 0.0
	_portrait_until.clear()
	_voice_until.clear()
	request_sequence = 0
	portrait_play_count = 0
	portrait_suppressed_count = 0
	voice_play_count = 0
	voice_suppressed_count = 0
	rejected_request_count = 0


func _clear_output(finish_voice := false) -> void:
	for slot: AwakeningCutInSlot in slots:
		slot.stop_immediately()
	active_slots.clear()
	pending_requests.clear()
	batch_remaining = 0.0
	if not finish_voice:
		voice_player.stop()
	if _darken_tween != null and _darken_tween.is_valid():
		_darken_tween.kill()
	darken.color.a = 0.0


## Snapshot the caster's side at cast time. Database profiles are shared by mirror teams.
## A false return only means no presentation was scheduled.
func request_skill(skill_id: StringName, context: Dictionary = {}) -> bool:
	var database := CombatData.database()
	if database == null:
		push_error("Cannot present awakening without CombatDatabase")
		return false
	var profile := database.get_awakening_cutin_profile_for_skill(skill_id)
	if profile == null:
		push_error("Missing awakening cut-in profile for %s" % skill_id)
		return false
	return request_cutin(profile, context)


## Coalesce simultaneous casts in arrival order. Skipped portraits never queue
## audio or a late replay. A mirror match gets one portrait per side but one voice.
func request_cutin(profile: AwakeningCutInProfileDefinition, context: Dictionary = {}) -> bool:
	if profile == null or not ResourceLoader.exists(profile.portrait_path):
		push_error("Missing awakening profile or portrait: %s" % profile)
		return false
	request_sequence += 1
	var enemy := profile.faction == "enemy"
	var source: Variant = context.get("source")
	if is_instance_valid(source) and source.has_method("get_team"):
		enemy = source.get_team() == &"enemy"
	var key := "%s/%s" % [profile.skill_id, enemy]
	if frequency == Frequency.OFF or (frequency == Frequency.SMART and (
			_clock < _next_batch or _clock < _portrait_until.get(key, 0.0)
			or pending_requests.any(func(item: Dictionary) -> bool: return item.key == key))):
		portrait_suppressed_count += 1
		return false
	# SceneTree test and boot requests can arrive before the pool enters _ready.
	if active_slots.size() + pending_requests.size() >= MAX_SLOTS:
		rejected_request_count += 1
		return false
	pending_requests.append({"profile": profile, "enemy": enemy, "key": key, "sequence": request_sequence})
	if pending_requests.size() == 1:
		batch_remaining = BATCH_WINDOW
	return true


## The independent tuning scene may preview any composition without playing audio.
func preview_static(profiles: Array[AwakeningCutInProfileDefinition]) -> void:
	_clear_output()
	for profile: AwakeningCutInProfileDefinition in profiles:
		if active_slots.size() >= slots.size():
			break
		_start_slot(profile, profile.faction == "enemy", active_slots.size() + 1, true)
	refresh_active_layouts()
	if not active_slots.is_empty():
		_show_darken()


func _flush_pending_requests() -> void:
	if pending_requests.is_empty():
		return
	var first: AwakeningCutInProfileDefinition
	for request: Dictionary in pending_requests:
		if not _start_slot(request.profile, request.enemy, request.sequence, false):
			rejected_request_count += 1
			continue
		_portrait_until[request.key] = _clock + PORTRAIT_REPEAT
		portrait_play_count += 1
		if first == null:
			first = request.profile
	pending_requests.clear()
	batch_remaining = 0.0
	if first != null:
		_next_batch = _clock + BATCH_GAP
		refresh_active_layouts()
		_show_darken()
		_try_play_first_voice(first)


## Reserve a side before showing the slot. Never tween in from a full-screen rect.
func _start_slot(profile: AwakeningCutInProfileDefinition, enemy: bool, sequence: int, still: bool) -> bool:
	var slot := _next_free_slot()
	if slot == null:
		return false
	var right := enemy if _side_count(enemy) < 2 else not enemy
	var row := _side_count(right)
	var layout := _layout_rect(right, row, row + 1)
	if not slot.present(profile, layout, right, enemy, sequence, still):
		return false
	active_slots.append(slot)
	return true


func _next_free_slot() -> AwakeningCutInSlot:
	for slot: AwakeningCutInSlot in slots:
		if not active_slots.has(slot) and slot.current_profile == null:
			return slot
	return null


func _side_count(right: bool) -> int:
	var count := 0
	for slot: AwakeningCutInSlot in active_slots:
		if slot.right_side == right:
			count += 1
	return count


## Preserve a pixel-space 308:560 panel and a clear central lane at any aspect.
## The upper right controls and lower HUD remain outside both rows.
func _layout_rect(right: bool, row: int, count: int) -> Rect2:
	var viewport_aspect := maxf(slot_root.size.x, 1.0) / maxf(slot_root.size.y, 1.0)
	var ratio := CutInLook.PORTRAIT_ASPECT_RATIO / viewport_aspect
	var height := (0.49 if count == 1 else 0.334) * minf(panel_scale.x, panel_scale.y)
	height = minf(height, minf(0.205 / ratio, 0.685 if count == 1 else 0.335))
	var width := height * ratio
	var gap := 0.012
	var top := 0.49 - (height * count + gap * (count - 1)) * 0.5
	return Rect2(0.982 - width if right else 0.018, top + row * (height + gap), width, height)


## Existing slots keep their side for the full timeline, including overflow.
func refresh_active_layouts(animated := false) -> void:
	for right: bool in [false, true]:
		var row := 0
		var count := _side_count(right)
		for slot: AwakeningCutInSlot in active_slots:
			if slot.right_side == right:
				slot.apply_layout(_layout_rect(right, row, count), animated)
				row += 1


func _try_play_first_voice(profile: AwakeningCutInProfileDefinition) -> void:
	if profile.audio_path.is_empty():
		return
	if not voice_enabled or voice_player.playing or (frequency == Frequency.SMART and (
			_clock < _next_voice or _clock < _voice_until.get(profile.skill_id, 0.0))):
		voice_suppressed_count += 1
		return
	var stream := load(profile.audio_path) as AudioStream
	if stream == null:
		push_error("Missing awakening voice: %s" % profile.audio_path)
		return
	voice_player.stream = stream
	voice_player.volume_db = profile.voice_volume_db
	voice_player.play()
	voice_play_count += 1
	_next_voice = _clock + VOICE_GAP
	_voice_until[profile.skill_id] = _clock + VOICE_REPEAT


func _on_slot_finished(slot: AwakeningCutInSlot) -> void:
	active_slots.erase(slot)
	if active_slots.is_empty():
		_hide_darken()
	else:
		refresh_active_layouts(true)


func _show_darken() -> void:
	_tween_darken(darken_alpha, 0.10)


func _hide_darken() -> void:
	_tween_darken(0.0, 0.12)


func _tween_darken(alpha: float, duration: float) -> void:
	if _darken_tween != null and _darken_tween.is_valid():
		_darken_tween.kill()
	if is_equal_approx(darken.color.a, alpha):
		return
	_darken_tween = create_tween()
	_darken_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_darken_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_darken_tween.tween_property(darken, "color:a", alpha, duration)
