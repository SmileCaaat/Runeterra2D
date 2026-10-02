extends Node3D
## F6 preview: R replays the skill, Space pauses/resumes. --capture exports timed PNGs to user://ghostship_frames.
const SHIP = preload("res://assets/vfx/garen_ghostship/garen_ghostship_vfx.tscn")
var _ship: Node3D
var _elapsed := 0.0
var _crashed := false
var _capture := false
var _frame_index := 0
var _times := [0.08, 0.3, 0.65, 1.12, 1.55, 2.05, 2.65, 3.5]

func _ready() -> void:
	_capture = OS.get_cmdline_user_args().has("--capture")
	if _capture:
		DirAccess.make_dir_recursive_absolute("user://ghostship_frames")
	_replay()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_R:
			_replay()
		elif event.keycode == KEY_SPACE:
			get_tree().paused = not get_tree().paused

func _replay() -> void:
	if is_instance_valid(_ship):
		_ship.queue_free()
	_ship = SHIP.instantiate()
	add_child(_ship)
	_ship.process_mode = Node.PROCESS_MODE_PAUSABLE
	_ship.play_flight(Vector3(5, 0, 0), 1.6875, 1.0)
	_elapsed = 0.0
	_crashed = false

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_elapsed += delta
	if not _crashed and _elapsed >= 1.6875:
		_ship.trigger_impact()
		_crashed = true
	if _capture and _frame_index < _times.size() and _elapsed >= _times[_frame_index] / 0.8:
		var frame := _frame_index
		_frame_index += 1
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://ghostship_frames/%02d.png" % frame)
		print("CAPTURE ", frame, " at ", _elapsed)
	if _capture and _elapsed > 5.125:
		print("FRAMES: ", ProjectSettings.globalize_path("user://ghostship_frames"))
		get_tree().quit()
	elif not _capture and _elapsed > 5.625:
		_replay()



