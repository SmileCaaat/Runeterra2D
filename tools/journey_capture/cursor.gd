extends Control

## MovieWriter omits the OS cursor. Draw the actual injected pointer position
## and a short click ripple on top of the game. This layer consumes no input.
var point:=Vector2(1180,838)
var down:=false
var _ring:=0.
var _alpha:=0.
var _since:=2.


func move(at: Vector2) -> void:
	point=at
	_since=0.


func press(value: bool) -> void:
	_since=0.
	down=value
	if value:
		_ring=1.


func _process(delta: float) -> void:
	_since+=delta
	_ring=maxf(0.,_ring-2.94*delta)
	_alpha=move_toward(_alpha,1. if _since<1.19 else 0.,delta*6.)
	queue_redraw()


func _draw() -> void:
	if _alpha<=0.:
		return
	if _ring>0.:
		draw_arc(point,9.+33.*(1.-_ring),0.,TAU,42,Color(1.,.84,.52,.87*_ring),3.,true)
	draw_set_transform(point,0.,Vector2.ONE*(.89 if down else 1.0))
	var shape:=PackedVector2Array([Vector2.ZERO,Vector2(5,33),Vector2(11,25),Vector2(19,39),Vector2(25,35),Vector2(17,22),Vector2(29,21),Vector2.ZERO])
	draw_polyline(shape,Color(.065,.116,.165,_alpha),5.3,true)
	draw_colored_polygon(shape,Color(.99,.89,.65,_alpha))
	draw_colored_polygon(PackedVector2Array([Vector2(4,6),Vector2(8,24),Vector2(12,19),Vector2(20,18)]),Color(.08,.37,.38,_alpha))
	draw_line(Vector2(8,11),Vector2(11,17),Color(1.,.9,.64,_alpha),1.7,true)
