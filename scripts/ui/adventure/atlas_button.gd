extends Button

## Native focus, hover and pressed behaviour. Ledger actions always pair the
## narrative choice with visible costs and effects before confirmation.
@export_enum("Tab","Action","Dispatch","Close","Medallion","Pennant","Option","Cloth","Paper") var style := 0
@export_range(-1,7) var picture := -1
@export_range(16,32) var font_size := 20
@export var caption := "":
	set(value):
		if value!=caption:
			caption=value
			accessibility_name=value
			queue_redraw()
var detail := "":
	set(value):
		if value!=detail:
			detail=value
			queue_redraw()


func _ready() -> void:
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for s: Signal in [mouse_entered,mouse_exited,focus_entered,focus_exited,button_down,button_up]:
		s.connect(queue_redraw)


func _draw() -> void:
	var hot:=(is_hovered() or has_focus()) and not disabled
	var box:=Rect2(Vector2.ZERO,size)
	var ink:=AtlasArt.ALERT if hot else AtlasArt.INK
	if disabled:
		ink=Color("816e54")
	if style==4:
		if hot:
			draw_line(Vector2(76,size.y-17),size-Vector2(27,17),AtlasArt.BANNER,2.,true)
		return
	if style==3:
		draw_circle(size*.5,17.,AtlasArt.ALERT if hot else AtlasArt.BANNER,true,-1,true)
		draw_arc(size*.5,17.,0,TAU,34,AtlasArt.INK,2.,true)
		AtlasArt.write(self,"×",Vector2(0,size.y*.5+8),26,AtlasArt.LIGHT,size.x,HORIZONTAL_ALIGNMENT_CENTER)
		return
	if style==2:
		if hot:
			draw_rect(box,Color("ecac4259"))
		draw_line(Vector2(0,size.y),size,Color(AtlasArt.RULE,.85),1.)
		AtlasArt.write(self,caption,Vector2(10,26),20,ink,size.x-17)
		AtlasArt.write(self,detail,Vector2(10,51),17,AtlasArt.TEAL,size.x-17)
		return
	var bright:=style==5 or style==7
	if style==5:
		var dye:=AtlasArt.BANNER if hot else AtlasArt.TEAL
		if disabled:
			dye=Color("728986")
		AtlasArt.band(self,box,dye)
	elif style==8:
		AtlasArt.field(self,box)
	elif style in [1,6]:
		var dye:=Color("fffcdd") if not hot else Color("ffd478")
		if disabled:
			dye=Color("edd9b6")
		if button_pressed:
			dye=Color("ffbd55")
		var contour:=JourneyArt.bevel(box.grow(-1),7.)
		draw_colored_polygon(contour,dye)
		JourneyArt.rule(self,contour,AtlasArt.ALERT if hot or button_pressed else AtlasArt.RULE,2.)
	elif hot:
		draw_rect(box.grow(-4.),Color("ffffff20") if bright else Color("ffb12e4f"))
	if bright:
		ink=AtlasArt.LIGHT if not hot else Color("ffdf82")
	var pad:=0.
	if picture>=0:
		AtlasArt.icon(self,picture,Vector2(26,size.y*.5),minf(43.,size.y-4))
		pad=45.
	if not detail.is_empty():
		AtlasArt.write(self,caption,Vector2(pad,27),21,ink,size.x-pad,HORIZONTAL_ALIGNMENT_CENTER)
		AtlasArt.write(self,detail,Vector2(pad,52),17,AtlasArt.MUTED,size.x-pad,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		AtlasArt.write(self,caption,Vector2(pad,size.y*.5+font_size*.346),font_size,ink,size.x-pad,HORIZONTAL_ALIGNMENT_CENTER)
