extends Control

## Preview thread and cloth locally. Only confirmation submits a public flag
## number to the host. Closing this pocket does not modify the live company.
signal chosen(code: int)
var _dye := 0
var _mark := 0


func _ready() -> void:
	$Close.pressed.connect(hide)
	$Apply.pressed.connect(_apply)
	if AtlasArt.SILKS.size()*AtlasArt.MOTIFS.size()!=OverlandWorld.FLAG_COUNT or AtlasArt.SILK_NAMES.size()!=AtlasArt.SILKS.size():
		push_error("The company flag catalogue does not match the community protocol.")
		$Apply.disabled=true
		return
	for panel: GridContainer in [$Cloth,$Marks]:
		for button: Button in panel.get_children():
			var i:=button.get_index()
			var symbol:=panel==$Marks
			button.accessibility_name=AtlasArt.MOTIFS[i] if symbol else AtlasArt.SILK_NAMES[i]
			button.tooltip_text=button.accessibility_name
			button.draw.connect(_paint.bind(button,symbol,i))
			button.pressed.connect(_choose.bind(symbol,i))
			for event: Signal in [button.mouse_entered,button.mouse_exited,button.focus_entered,button.focus_exited]:
				event.connect(button.queue_redraw)


func open(current: int) -> void:
	_dye=current%AtlasArt.SILKS.size()
	_mark=current/AtlasArt.SILKS.size()
	show()
	_redraw()


func _choose(symbol: bool, index: int) -> void:
	if symbol:
		_mark=index
	else:
		_dye=index
	_redraw()


func _redraw() -> void:
	for group: GridContainer in [$Cloth,$Marks]:
		for button: Button in group.get_children():
			button.queue_redraw()
	queue_redraw()


func _apply() -> void:
	chosen.emit(_mark*AtlasArt.SILKS.size()+_dye)
	hide()


func _paint(button: Button, symbol: bool, i: int) -> void:
	var center:=button.size*.5
	var selected:=i==(_mark if symbol else _dye)
	var hot:=button.is_hovered() or button.has_focus()
	if selected or hot:
		var badge:=JourneyArt.bevel(Rect2(Vector2.ZERO,button.size).grow(-1.),9.)
		button.draw_colored_polygon(badge,Color("ffd36c") if selected else Color("ffefbf"))
		JourneyArt.rule(button,badge,AtlasArt.ALERT if selected else AtlasArt.GOLD,2.)
	if symbol:
		AtlasArt.pennant(button,center-Vector2(0,2),18.,AtlasArt.SILKS[_dye],i)
	else:
		var fabric: Color=AtlasArt.SILKS[i]
		button.draw_circle(center,19.,AtlasArt.INK,true,-1.,true)
		button.draw_circle(center,17.,fabric,true,-1.,true)
		button.draw_arc(center,14.,-PI*.93,-PI*.21,16,fabric.lightened(.39),2.,true)
		if selected:
			button.draw_polyline(PackedVector2Array([center+Vector2(-9,0),center+Vector2(-2,7),center+Vector2(10,-8)]),AtlasArt.LIGHT,3.,true)


func _draw() -> void:
	AtlasArt.field(self,Rect2(Vector2.ZERO,size))
	AtlasArt.pennant(self,Vector2(82,73),37.,AtlasArt.SILKS[_dye],_mark)
	AtlasArt.write(self,"绣制团旗",Vector2(146,70),34,AtlasArt.INK,-1,HORIZONTAL_ALIGNMENT_LEFT,true)
	AtlasArt.write(self,AtlasArt.SILK_NAMES[_dye]+"   ·   "+AtlasArt.MOTIFS[_mark],Vector2(146,109),22,AtlasArt.TEAL)
	draw_line(Vector2(30,139),Vector2(size.x-30,139),AtlasArt.RULE,1.6,true)
	AtlasArt.write(self,"选一块旗布",Vector2(40,183),23,AtlasArt.MUTED)
	AtlasArt.write(self,"挑一个纹样",Vector2(40,355),23,AtlasArt.MUTED)
