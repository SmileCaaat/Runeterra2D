extends Control

## Click areas follow the projected markers, including the nameplate above a
## guard. The stage alone decides whether contact can launch a fight.
@onready var _camera: Camera3D = $"../../Rig/Camera"
@onready var _party: Node3D = $"../../Player"
@onready var _guard: Node3D = $"../../Guard"
@onready var _exit: Node3D = $"../../Exit"
@onready var _chest: Node3D = $"../../Chest"
var _targets: Dictionary = {}
var _elapsed := 0.0
var _guard_name := ""
var _target := Vector3.ZERO
var _walking := false
var _has_key := false
var _claimed := false


## Update presentation from the visit state, without retaining combat actors.
func refresh(guard_name: String, cleared: bool, claimed: bool) -> void:
	_guard_name = guard_name
	_has_key = cleared
	_claimed = claimed
	queue_redraw()


## A click destination is hidden immediately when directional movement takes over.
func indicate(walking: bool, point := Vector3.ZERO) -> void:
	_walking = walking
	_target = point


## Screen-space hit test for the currently drawn markers.
func point_at(at: Vector2) -> Node3D:
	for site: Node3D in _targets:
		if _targets[site].has_point(at):
			return site
	return null


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()


func _draw() -> void:
	_targets.clear()
	if _walking:
		var goal := _camera.unproject_position(_target)
		_ring(goal,25.0+6.0*sin(_elapsed*6.0),JourneyArt.LIGHT)
	var feet := _camera.unproject_position(_party.global_position)
	_ring(feet,48.0,JourneyArt.AQUA)
	var cursor := _camera.unproject_position(_party.global_position+Vector3.UP*2.27)
	cursor.y += 4.0*sin(_elapsed*3.4)
	AtlasArt.pennant(self,cursor,18.)
	if _guard.visible:
		_mark(_guard,"守卫  ·  "+_guard_name,2.64,Color("ae4027"))
	if not _claimed and _has_key:
		_mark(_chest,"试炼宝箱",2.12,Color("95580f"))
	_mark(_exit,"出城",1.25,AtlasArt.TEAL)


func _ring(at: Vector2, radius: float, color: Color) -> void:
	draw_set_transform(at,0,Vector2(1,.448))
	for pair: Vector2 in [Vector2(.26,PI-.26), Vector2(PI+.26,TAU-.26)]:
		draw_arc(Vector2.ZERO,radius,pair.x,pair.y,48,Color(JourneyArt.INK,.82),9.0,true)
		draw_arc(Vector2.ZERO,radius,pair.x,pair.y,48,color,4.5,true)
	draw_set_transform(Vector2.ZERO)


func _mark(site: Node3D, caption: String, height: float, tint: Color) -> void:
	var foot := _camera.unproject_position(site.global_position)
	if foot.x < -30.0 or foot.x > size.x+30.0 or foot.y < 50.0 or foot.y > size.y-78.0:
		return
	var head := _camera.unproject_position(site.global_position + Vector3.UP*height)
	var font := get_theme_default_font()
	var fs := 22
	var w := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x+51.0
	head.x = clampf(head.x,w*.5+17.0,size.x-w*.5-17)
	head.y = maxf(170,head.y)
	var box := Rect2(head-Vector2(.5*w,24), Vector2(w,48))
	_targets[site] = box.merge(Rect2(foot-Vector2(w*.5,28), Vector2(w,58)))
	AtlasArt.band(self,box,tint,8.)
	AtlasArt.write(self,caption,Vector2(box.position.x,head.y+8),fs,AtlasArt.LIGHT,w,HORIZONTAL_ALIGNMENT_CENTER)
	var tip := head + Vector2(0,29)
	JourneyArt.lozenge(self,tip,8,11,AtlasArt.INK)
	JourneyArt.lozenge(self,tip,5,8,AtlasArt.GOLD)
