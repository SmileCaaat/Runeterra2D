extends RefCounted

## The transparent painted sheet is 1448 x 1086. These twelve source crops
## leave the transparent gutters clear. Draw without resizing the original.
const PLATE: Texture2D = preload("res://assets/ui/expedition/caravan_goods.png")
const GUTTERS := [
	Rect2(0,0,359,354),Rect2(360,0,365,354),Rect2(726,0,363,354),Rect2(1090,0,358,354),
	Rect2(0,355,363,364),Rect2(364,355,361,364),Rect2(726,355,360,364),Rect2(1087,355,361,364),
	Rect2(0,720,345,366),Rect2(346,720,374,366),Rect2(721,720,364,366),Rect2(1086,720,362,366),
]
const GREEN := Color("13694d")
const SAND := Color("a16636")
const INK := AtlasArt.INK
const TEAL := AtlasArt.TEAL
const MUTED := AtlasArt.MUTED
const ALERT := AtlasArt.ALERT
const RULE := AtlasArt.RULE


static func badge(canvas: CanvasItem, id: int, center: Vector2, diameter: float) -> void:
	var src: Rect2=GUTTERS[id]
	var extent:=src.size*(diameter/maxf(src.size.x,src.size.y))
	canvas.draw_texture_rect_region(PLATE,Rect2(center-extent*.5,extent),src)


static func seal(canvas: Control, region: int, x: float, y: float, radius:=19.) -> void:
	AtlasArt.shield(canvas,Vector2(x,y),radius,Color(OverlandRoutes.TERRAIN.geography.realms[region][1]),region)


static func land(index: int) -> String:
	return "双城海峡" if index==3 else OverlandRoutes.TERRAIN.geography.realms[index][0]


static func tint(value: int) -> Color:
	return GREEN if value>0 else (ALERT if value<0 else MUTED)


static func money(n: int) -> String:
	return "　%+d 银" % n if n!=0 else ""


static func remaining(w: OverlandWorld, end: int) -> String:
	var t:=maxi(0,ceili((end-w.tick)*OverlandWorld.STEP))
	return "%d 分 %02d 秒" % [floori(t/60.),t%60] if t>=60 else "%d 秒" % t
