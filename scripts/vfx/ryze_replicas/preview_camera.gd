extends Camera3D

## Free-fly preview camera. Hold RMB to look.
## WASD move, E/Ctrl up-down, Shift boost, wheel speed, F look at focus.

@export var move_speed := 4.5
@export var boost_scale := 3.0
@export var look_sensitivity := 0.0028
@export var min_speed := 0.4
@export var max_speed := 36.0
@export var focus_point := Vector3(0, 1.1, -0.35)

var _yaw := 0.0
var _pitch := 0.0
var _speed := 4.5

func _ready() -> void:
	current = true
	_speed = move_speed
	look_at(focus_point, Vector3.UP)
	_pitch = rotation.x
	_yaw = rotation.y
	_build_hint()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_RIGHT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if button.pressed else Input.MOUSE_MODE_VISIBLE
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_speed = minf(_speed * 1.18, max_speed)
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_speed = maxf(_speed / 1.18, min_speed)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		_yaw -= motion.relative.x * look_sensitivity
		_pitch -= motion.relative.y * look_sensitivity
		_pitch = clampf(_pitch, deg_to_rad(-89.0), deg_to_rad(89.0))
		rotation = Vector3(_pitch, _yaw, 0.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F:
			look_at(focus_point, Vector3.UP)
			_pitch = rotation.x
			_yaw = rotation.y
		elif event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(delta: float) -> void:
	var wish := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		wish.z -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		wish.z += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		wish.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		wish.x += 1.0
	if Input.is_physical_key_pressed(KEY_E):
		wish.y += 1.0
	if Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_CTRL):
		wish.y -= 1.0
	if wish == Vector3.ZERO:
		return
	var speed := _speed * (boost_scale if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
	global_position += (global_transform.basis * wish.normalized()) * speed * delta

func _build_hint() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(14, 12)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.05, 0.08, 0.55)
	style.set_corner_radius_all(6)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = "右键拖拽 转向\nWASD 移动    E/Ctrl 升降\nShift 加速    滚轮 调速度\nF 看向特效    Esc 释放鼠标"
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0, 0.92))
	panel.add_child(label)
