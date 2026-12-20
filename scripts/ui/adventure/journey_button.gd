class_name JourneyButton
extends Button

## Scene-authored hit rectangles and native button semantics, with a painted face.
enum Kind { ACTION, UTILITY }
@export var kind := Kind.UTILITY
@export var caption := "":
	set(value):
		caption = value
		accessibility_name = value
		queue_redraw()


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for event: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		event.connect(queue_redraw)


func _draw() -> void:
	var hot := (is_hovered() or has_focus()) and not disabled
	var primary := kind == Kind.ACTION and not disabled
	var box := Rect2(Vector2(2,2), size - Vector2(4,4))
	if is_pressed() and not toggle_mode:
		box.position.y += 2.0
	var mid := box.get_center()
	var tip := 13.0 if kind == Kind.ACTION else 9.0
	var edge := JourneyArt.LIGHT if hot else JourneyArt.GOLD
	var color := JourneyArt.IVORY
	var top := Color("183546")
	var base := Color("071421")
	if hot:
		top = Color("246075")
		base = Color("092337")
	if primary:
		top = Color("fff2b5") if hot else Color("ffdf92")
		base = Color("dba550") if hot else Color("c28539")
		color = Color("382410")
	if disabled:
		if not hot:
			edge = Color("92a6ab")
			color = Color("dddccf")
			top = Color("223643")
		base = Color("12212a")
	var under := box
	under.position.y += 4.0
	draw_colored_polygon(JourneyArt.bevel(under.grow(2),tip),JourneyArt.SHADOW)
	var shape := JourneyArt.bevel(box,tip)
	draw_polygon(shape, PackedColorArray([top,top,top,base,base,base,base,top]))
	JourneyArt.rule(self,shape,edge,2.8 if hot else 1.65)
	if primary:
		JourneyArt.rule(self, JourneyArt.bevel(box.grow(-5),tip-3), Color("935b2c"),1.15)
		for signum: float in [-1.0,1.0]:
			var p := mid+Vector2(signum*(box.size.x*.5-31.0),0)
			var ink := Color("905c23")
			JourneyArt.lozenge(self,p,6.5,9,ink)
			JourneyArt.lozenge(self,p,3.5,5,JourneyArt.LIGHT)
	var fs := 30 if primary else 24
	var font := get_theme_default_font()
	var baseline := (font.get_ascent(fs)-font.get_descent(fs))*.5
	draw_string(font,Vector2(box.position.x,mid.y+baseline),tr(caption),HORIZONTAL_ALIGNMENT_CENTER,box.size.x,fs,color)
