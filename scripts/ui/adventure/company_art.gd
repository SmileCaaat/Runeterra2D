extends RefCounted

## Original 1254×1254 contact sheet, 4×4 cells at 313.5px intervals.
## Keep the source intact. UVs use its measured cell edges and a 4px inset.
## Members and battlefield template keys are deliberately independent.
const FACES: Texture2D=preload("res://assets/ui/expedition/wayfarers.png")
const Profiles:=preload("res://scripts/adventure/member_profiles.gd")
const C:=Profiles.C
const PORTRAITS:=[-1,-1,0,1,2,3,4,5,6,7,8,9,10,11,12,13]
const EDGES:=[0.,313.,627.,940.,1254.]
const LAGOON:=Color("1b5963")
const HONEY:=Color("ffcf73")
const MINT:=Color("a5f1d0")
const NAVY:=Color("122b38")
## Canvas draw commands keep RIDs only. Retain these two database textures
## across frames to prevent their release before the renderer consumes them.
static var _leaders: Dictionary={}
const BRASS:=Color("b97c37")
const WHITE:=Color("fff6dd")


## Clip a square portrait to the chamfered metal frame. Negative indices
## select a supplied face via CombatDatabase instead of aliasing an atlas cell.
static func face(c: CanvasItem, center: Vector2, side: float, id: int, trip: Expedition, rim:=AtlasArt.GOLD, shade:=Color.WHITE) -> void:
	var index: int=PORTRAITS[id]
	if index>=0:
		_tile(c,center,side,index,rim,shade)
		return
	var key:=Profiles.kit(id,trip)
	if not _leaders.has(key):
		var portrait:=JourneyArt.portrait(key)
		if not portrait:
			return
		_leaders[key]=portrait
	var tex: Texture2D=_leaders[key]
	var width:=minf(tex.get_width(),tex.get_height())
	_frame(c,center,side,tex,Rect2((tex.get_size()-Vector2.ONE*width)*.5,Vector2.ONE*width),rim,shade)


static func opponent(c: CanvasItem, center: Vector2, side: float, kit: String, shade:=Color.WHITE) -> void:
	var rim:=Color("da7448")
	if kit=="crab":
		var r:=side*.42
		var badge:=JourneyArt.bevel(Rect2(center-Vector2.ONE*side*.5,Vector2.ONE*side),side*.14)
		c.draw_colored_polygon(badge,Color("174456"))
		JourneyArt.rule(c,badge,rim,2.0)
		var shell:=Color("91dec4")*shade
		for direction in [-1.,1.]:
			for i in 3:
				var start:=center+Vector2(direction*.31,i*.21-.12)*r
				c.draw_line(start,start+Vector2(direction*.38,.22)*r,shell,side*.05,true)
			c.draw_arc(center+Vector2(direction*.64,-.38)*r,.22*r,-.68,3.9,12,shell,side*.09,true)
		c.draw_circle(center,.51*r,shell,true,-1,true)
		for direction in [-1.,1.]:
			c.draw_circle(center+Vector2(direction*.2,-.23)*r,.1*r,NAVY,true,-1,true)
		return
	_tile(c,center,side,14 if kit=="garen" else 15,rim,shade)


static func _tile(c: CanvasItem, center: Vector2, side: float, index: int, rim: Color, shade: Color) -> void:
	var x:=index%4
	var y:=floori(index/4.)
	var cell:=Rect2(EDGES[x],EDGES[y],EDGES[x+1]-EDGES[x],EDGES[y+1]-EDGES[y])
	_frame(c,center,side,FACES,cell.grow(-4.),rim,shade)


static func _frame(c: CanvasItem, center: Vector2, side: float, tex: Texture2D, region: Rect2, rim: Color, shade: Color) -> void:
	var rect:=Rect2(center-Vector2.ONE*side*.5,Vector2.ONE*side)
	var tip:=side*.135
	c.draw_colored_polygon(JourneyArt.bevel(rect.grow(2.5),tip),NAVY)
	var path:=JourneyArt.bevel(rect,tip)
	var uv:=PackedVector2Array()
	for v in path:
		uv.append((region.position+(v-rect.position)/side*region.size)/tex.get_size())
	c.draw_colored_polygon(path,shade,uv,tex)
	JourneyArt.rule(c,path,rim,clampf(side*.024,1.5,3.8))


static func centered(c: Control, message: String, x: float, y: float, width: float, font_size: int, ink: Color, title:=false) -> void:
	AtlasArt.write(c,message,Vector2(x-width*.5,y),font_size,ink,width,HORIZONTAL_ALIGNMENT_CENTER,title)
