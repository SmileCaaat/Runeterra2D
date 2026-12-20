extends Control

## A compact navigable chart sampled from the same immutable height bake.
## World positions project into the parchment at 1:1 aspect on both axes.
signal pointed(world_point: Vector2)
const GEO := OverlandRoutes.TERRAIN
var _chart: ImageTexture
var _inner := Rect2()
@onready var _view: AtlasCamera = $"../../Marches"
@onready var _clock: CampaignClock = get_node("/root/Campaign")


func _ready() -> void:
	_inner = Rect2(Vector2(13,13),size-Vector2(26,26))
	var chart := Image.create_empty(GEO.extent.x,GEO.extent.y,false,Image.FORMAT_RGB8)
	var stride := GEO.extent.x*2+1
	var palette: Array[Color] = []
	for realm: Array in GEO.geography.realms:
		palette.append(Color(realm[1]).lerp(Color("fae59d"),.31))
	for y in chart.get_height():
		for x in chart.get_width():
			var h := GEO.heights[y*2*stride+x*2]
			var ink := Color("275563")
			if h>.06:
				ink = palette[GEO.realms[y*(GEO.extent.x+1)+x]].lightened(clampf((h-3.)*.048,0.,.52))
			chart.set_pixel(x,y,ink)
	_chart = ImageTexture.create_from_image(chart)


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT) or (event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT):
		pointed.emit(((event.position.clamp(_inner.position,_inner.end)-_inner.position)/_inner.size-Vector2(.5,.5))*Vector2(GEO.extent))
		accept_event()


func _project(at: Vector2) -> Vector2:
	return (at/Vector2(GEO.extent)+Vector2(.5,.5))*_inner.size+_inner.position


func _draw() -> void:
	AtlasArt.field(self,Rect2(Vector2.ZERO,size))
	draw_texture_rect(_chart,_inner,false)
	if not _clock.connected:
		return
	var corners := PackedVector2Array()
	for uv: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var point := _project(_view.point_at(uv*get_viewport_rect().size))
		corners.append(point.clamp(_inner.position,_inner.end))
	JourneyArt.rule(self,corners,AtlasArt.LIGHT,1.45)
	var at := _project(_clock.party().pos)
	draw_circle(at,5.0,Color("2e251b"),true,-1,true)
	JourneyArt.lozenge(self,at,3.0,4.0,AtlasArt.LIGHT)
