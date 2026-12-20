extends Button

## Native focus and hit tests for ledger tabs, stock rows, agreements and
## dispatches. Scene-owned rows receive only formatted, read-only values.
const P := preload("res://scripts/ui/adventure/ledger/paper.gd")
@export_enum("Bookmark","Trade","House","Mission") var form:=0
@export var title:=""
var subline:=""
var number:=""
var small:=""
var mark:=-1
var chosen:=false
var tint:=P.TEAL
var prices: Array=[]
var key:=-1


func _ready() -> void:
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	for s: Signal in [mouse_entered,mouse_exited,focus_entered,focus_exited,button_down,button_up]:
		s.connect(queue_redraw)


## One stable row can display a new site without replacing keyboard focus.
func present(selected: bool, flag: int, heading: String, supporting: String, amount: String, color: Color, fine: String="") -> void:
	chosen=selected
	mark=flag
	title=heading
	subline=supporting
	number=amount
	tint=color
	small=fine
	accessibility_name=" ".join([heading,supporting,amount,fine])
	queue_redraw()


func _draw() -> void:
	var hot:=has_focus() or is_hovered()
	var box:=Rect2(Vector2.ZERO,size)
	var y:=size.y*.5
	if form==0:
		var dye:=Color("b84424") if chosen else (Color("177985") if hot else Color("17495a"))
		AtlasArt.band(self,box,dye,8.)
		AtlasArt.write(self,str(get_index()+1),Vector2(26,y+6),17,AtlasArt.GOLD)
		AtlasArt.write(self,title,Vector2(50,y+9),25,AtlasArt.LIGHT,89,HORIZONTAL_ALIGNMENT_LEFT,true)
		return
	if hot or chosen:
		var polygon:=JourneyArt.bevel(box.grow(-1.),7.)
		draw_colored_polygon(polygon,Color("ffedb6") if not hot else Color("ffda84"))
		JourneyArt.rule(self,polygon,P.TEAL if chosen else P.SAND,1.7)
		draw_line(Vector2(4,10),Vector2(4,size.y-10),P.TEAL if chosen else P.SAND,5.)
	else:
		draw_line(Vector2(9,size.y),size-Vector2(6,0),Color(P.RULE,.72),1.2)
	if form==1:
		P.badge(self,mark,Vector2(43,y),59)
		AtlasArt.write(self,title,Vector2(85,y+8),22,P.INK)
		for i in prices.size():
			var cell: int=prices[i]
			var color: Color=[P.MUTED,P.INK,P.TEAL,P.ALERT if cell>0 else P.MUTED][i]
			AtlasArt.write(self,str(cell),Vector2(207+i*95,y+8),22,color,65,HORIZONTAL_ALIGNMENT_CENTER)
	elif form==2:
		P.seal(self,mark,28,y-1,14.)
		AtlasArt.write(self,title,Vector2(58,y+7),21,P.INK)
		AtlasArt.write(self,subline,Vector2(254,y+7),18,P.MUTED,156)
		AtlasArt.write(self,number,Vector2(407,y+7),19,tint,141,HORIZONTAL_ALIGNMENT_RIGHT)
	elif form==3:
		P.seal(self,mark,34,y-2,19.)
		AtlasArt.write(self,title,Vector2(70,y-4),23,P.INK,355,HORIZONTAL_ALIGNMENT_LEFT,true)
		AtlasArt.write(self,subline,Vector2(70,y+24),17,P.MUTED,383)
		AtlasArt.write(self,number,Vector2(435,y-5),19,tint,116,HORIZONTAL_ALIGNMENT_RIGHT)
		AtlasArt.write(self,small,Vector2(408,y+22),16,P.MUTED,143,HORIZONTAL_ALIGNMENT_RIGHT)
