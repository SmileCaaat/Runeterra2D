extends Control

## Quiet edge shading protects HUD contrast without a full-screen blur.
@export var compass := true
@export_range(0.0,1.0) var top := 0.73
@export_range(0.0,1.0) var bottom := 0.9


func _draw() -> void:
	for side: int in [0,1]:
		var a := 0.0 if side == 0 else size.y
		var b := 201.0 if side == 0 else size.y-287.0
		var shade := Color("06131f")
		shade.a = top if side == 0 else bottom
		var clear := Color(shade,0)
		draw_polygon(PackedVector2Array([Vector2(0,a),Vector2(size.x,a),Vector2(size.x,b),Vector2(0,b)]),PackedColorArray([shade,shade,clear,clear]))
	if compass:
		AtlasArt.field(self,Rect2(23,19,437,135))
		AtlasArt.shield(self,Vector2(94,79),35.,Color("2874ae"),0)
		draw_line(Vector2(140,47),Vector2(140,121),AtlasArt.RULE,1.4,true)
