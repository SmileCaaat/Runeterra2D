extends Control

## Public travel register. Buttons store the last displayed stable party ID,
## never an array index into a changing ENet roster. No private itineraries.
signal located(party_id: int)
const PAGE := 10
const GEO := OverlandRoutes.TERRAIN
const STATE := {"idle":"驻足","camp":"扎营","march":"行军"}
@onready var _clock: CampaignClock = get_node("/root/Campaign")
var _ids: Array[int] = []
var _page := 0
var _tick := -1
var _pages := 1


func _ready() -> void:
	$Close.pressed.connect(hide)
	$Next.pressed.connect(_turn.bind(1))
	$Previous.pressed.connect(_turn.bind(-1))
	for i in PAGE:
		var button: Button = get_node("Row%d" % i)
		button.pressed.connect(_choose.bind(button))
		button.draw.connect(_paint_row.bind(button))


## The local party occupies the first entry. The remaining order is stable
## through changes to fame, locations and connection IDs.
func open() -> void:
	_page=0
	show()
	_refresh()


func _turn(direction: int) -> void:
	_page=clampi(_page+direction,0,_pages-1)
	_refresh()


func _choose(button: Button) -> void:
	var id: int=button.get_meta(&"party",0)
	if _clock.connected and id>0 and _clock.world.parties.has(id):
		hide()
		located.emit(id)


func _process(_delta: float) -> void:
	if not visible:
		return
	if not _clock.connected or not _clock.session:
		hide()
	elif _clock.world.tick!=_tick:
		_refresh()


func _refresh() -> void:
	if not _clock.connected:
		return
	_tick=_clock.world.tick
	_ids.clear()
	for id: int in _clock.world.parties:
		if id>0 and id!=_clock.local_id:
			_ids.append(id)
	_ids.sort()
	_ids.push_front(_clock.local_id)
	_pages=ceili(float(_ids.size())/PAGE)
	_page=mini(_page,_pages-1)
	$Next.disabled=_page>=_pages-1
	$Previous.disabled=_page==0
	for i in PAGE:
		var index:=_page*PAGE+i
		var button: Button=get_node("Row%d" % i)
		button.visible=index<_ids.size()
		if button.visible:
			var p: Dictionary=_clock.world.parties[_ids[index]]
			button.set_meta(&"party",p.id)
			button.accessibility_name="定位"+p.name
			button.queue_redraw()
	queue_redraw()


func _paint_row(button: Button) -> void:
	var id:int=button.get_meta(&"party",0)
	if not _clock.connected or not _clock.world.parties.has(id):
		return
	var p: Dictionary=_clock.world.parties[id]
	var own:=id==_clock.local_id
	var tone:=AtlasArt.TEAL if own else AtlasArt.INK
	if button.is_hovered() or own:
		button.draw_rect(Rect2(Vector2.ZERO,button.size),Color("e8952440") if button.is_hovered() else Color("379f9f24"))
	button.draw_line(Vector2(0,button.size.y),button.size,Color(AtlasArt.RULE,.79),1.)
	var realm:int=GEO.realms[GEO.index(p.pos)]
	var region: Array=GEO.geography.realms[realm]
	var label: String=p.name+("  ·  我" if own else "")
	var place: String=_clock.world.sites[p.at].name if p.at!="" else region[0]
	var state: String="城内" if p.inside else STATE[p.mode]
	if p.mode=="march" and p.target!="":
		place="前往 "+_clock.world.sites[p.target].name
	elif p.mode=="march" and GEO.lanes[GEO.index(p.pos)]:
		state="航行"
	AtlasArt.company_flag(button,Vector2(21,25),15.,p.flag)
	AtlasArt.write(button,label,Vector2(51,33),21,tone,203)
	AtlasArt.write(button,state,Vector2(251,33),18,AtlasArt.TEAL,51)
	AtlasArt.write(button,place,Vector2(310,33),17,AtlasArt.MUTED,183,HORIZONTAL_ALIGNMENT_RIGHT)


func _draw() -> void:
	if not _clock.connected:
		return
	AtlasArt.field(self,Rect2(Vector2.ZERO,size))
	AtlasArt.company_flag(self,Vector2(59,43),23.,_clock.party().flag)
	AtlasArt.write(self,"同行旅团",Vector2(104,59),33,AtlasArt.INK,-1,HORIZONTAL_ALIGNMENT_LEFT,true)
	AtlasArt.write(self,"%d 在线   ·   %d 离线" % [_ids.size(),_clock.resting_count()],Vector2(271,56),19,AtlasArt.TEAL,208,HORIZONTAL_ALIGNMENT_RIGHT)
	AtlasArt.write(self,"点击队名跟随视角    ·    按 F 返回自己的旅团",Vector2(36,100),19,AtlasArt.MUTED)
	draw_line(Vector2(30,116),Vector2(size.x-30,116),AtlasArt.RULE,1.5)
	AtlasArt.write(self,"%d   /   %d" % [_page+1,_pages],Vector2(0,707),22,AtlasArt.TEAL,size.x,HORIZONTAL_ALIGNMENT_CENTER)
