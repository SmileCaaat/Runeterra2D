extends "res://scripts/stages/combat_arena.gd"


func _ready() -> void:
	super()
	set_meta(&"stage_mode", &"training")
	$Return/Back.pressed.connect(_leave)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_leave()


func _leave() -> void:
	get_node("/root/GameFlow").leave_training()
