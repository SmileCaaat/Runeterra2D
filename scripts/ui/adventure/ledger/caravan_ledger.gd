extends Control

## A modal view of a live world. The map handles all camera and travel intents.
## Number keys change leaves while the ledger owns focus. No scene is paused.
signal point(site: String, march: bool)
signal submitted(offer: Dictionary)
const C := preload("res://scripts/adventure/campaign/trade_charter.gd")
const P := preload("res://scripts/ui/adventure/ledger/paper.gd")
const BOOK: Texture2D=preload("res://assets/ui/expedition/expedition_log.png")
@onready var clock: CampaignClock=get_node("/root/Campaign")
@onready var leaves: Array[Control]=[$Outfit,$Trade,$Houses,$Dispatches,$Accounts]
var page:=0
var site:=""
var origin:=-1
var case_id:=-1
var goods:=0
var edge:=-1
var _tick:=-1
var _arrived:=""
var _hint:=""
var _hint_time:=0.0
var _snapshot: Dictionary={}
var _return_focus: Control


func _ready() -> void:
	$Close.pressed.connect(close)
	for tab in $Tabs.get_children():
		tab.pressed.connect(turn.bind(tab.get_index()))
	for leaf in leaves:
		for item in leaf.get_children():
			if item is Button and item.is_in_group("ledger_order"):
				item.button_down.connect(_freeze.bind(item))
				item.pressed.connect(_submit.bind(item))
				item.button_up.connect(_release.call_deferred.bind(item))


## A place selected before opening wins. On the road, suggest the traveler's
## destination or nearest settlement, never a fake purchasing location.
func open(at: String, leaf:=0, preferred:=-1) -> void:
	if not clock.connected or clock.party().is_empty():
		return
	var w:=clock.world
	var p:=clock.party()
	_return_focus=get_viewport().gui_get_focus_owner()
	_arrived=p.at
	site=at if w.sites.has(at) else nearby()
	goods=C.HOUSES[w.sites[site].realm][3]
	edge=-1
	origin=preferred
	case_id=w.council.jobs.get(origin,{}).get("id",-1)
	_hint_time=0.
	_snapshot.clear()
	show()
	turn(leaf)


func close() -> void:
	_snapshot.clear()
	get_viewport().gui_release_focus()
	hide()
	if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree():
		_return_focus.grab_focus()
	_return_focus=null


func nearby() -> String:
	var p:=clock.party()
	if p.at!="":
		return p.at
	if p.target!="":
		return p.target
	var place:=""
	var distance:=INF
	for town: Dictionary in clock.world.sites.values():
		var gap: float=p.pos.distance_squared_to(town.pos)
		if gap<distance:
			place=town.id
			distance=gap
	return place


func turn(index: int) -> void:
	page=posmod(index,leaves.size())
	_snapshot.clear()
	for i in leaves.size():
		leaves[i].visible=page==i
		var tab: Button=$Tabs.get_child(i)
		tab.chosen=page==i
		tab.queue_redraw()
		if tab.chosen:
			tab.grab_focus()
	refresh()


## Jumping to a route only moves the camera unless the traveler presses
## the separate departure control.
func navigate(destination: String, march: bool) -> void:
	if not clock.world.sites.has(destination):
		return
	close()
	point.emit(destination,march)


func inspect_market(destination: String, item: int) -> void:
	site=destination
	goods=item
	turn(1)


func refresh() -> void:
	if not visible or not clock.connected:
		return
	_tick=clock.world.tick
	leaves[page].refresh(clock.world,clock.party(),clock.world.sites[site])
	queue_redraw()


## Capture the exact quote at pointer-down. A server change between press
## and release must not confirm a different event, price or hire.
func _freeze(item: Button) -> void:
	if item.has_meta("offer"):
		_snapshot[item]=item.get_meta("offer").duplicate(true)


func _release(item: Button) -> void:
	_snapshot.erase(item)


func _submit(item: Button) -> void:
	var q: Dictionary=_snapshot.get(item,item.get_meta("offer",{}))
	_snapshot.erase(item)
	if q.is_empty() or not q.blocked.is_empty() or not visible:
		return
	var before: Dictionary=clock.party()
	var version: int=before.company.version
	submitted.emit(q)
	if clock.is_guest():
		_hint="等候主机回执…"
		_hint_time=.55
	elif before.company.version==version and before.last.is_empty():
		_hint="这笔委托已变更。"
		_hint_time=2.
	refresh()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
	elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		turn(page+(-1 if event.button_index==JOY_BUTTON_LEFT_SHOULDER else 1))
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_B: close()
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5: turn(event.keycode-KEY_1)
			KEY_PAGEUP: turn(page-1)
			KEY_PAGEDOWN: turn(page+1)
			_: return
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	if not clock.connected:
		close()
		return
	if _hint_time>0:
		_hint_time=maxf(0.,_hint_time-delta)
		queue_redraw()
	var p:=clock.party()
	if _arrived!=p.at:
		_arrived=p.at
		if _arrived!="":
			site=_arrived
			edge=-1
	if _tick!=clock.world.tick:
		refresh()


func _draw() -> void:
	if not visible or not clock.connected:
		return
	var w:=clock.world
	var p:=clock.party()
	draw_rect(Rect2(Vector2.ZERO,size),Color("102b3bc7"))
	draw_colored_polygon(JourneyArt.bevel(Rect2(227,100,1480,860),28.),Color("0b142989"))
	draw_texture_rect(BOOK,Rect2(207,47,1536,1024),false)
	for x in [317.,1034.]:
		draw_line(Vector2(x,209),Vector2(x+567,209),P.RULE,1.6,true)
		draw_line(Vector2(x,800),Vector2(x+567,800),P.RULE,1.6,true)
	# Every leaf has the same private account summary and location.
	AtlasArt.icon(self,0,Vector2(623,170),42)
	AtlasArt.write(self,str(p.gold),Vector2(649,179),22,P.INK,84)
	AtlasArt.icon(self,1,Vector2(752,170),41)
	AtlasArt.write(self,str(p.food),Vector2(778,179),22,P.INK,62)
	AtlasArt.write(self,"%d / 5" % (page+1),Vector2(818,177),17,P.MUTED,65,HORIZONTAL_ALIGNMENT_RIGHT)
	var message: String= "按 1–5 翻页　·　B / Esc 收起　·　世界仍在运行"
	var color:=AtlasArt.LIGHT
	if _hint_time>0:
		message=_hint
	elif p.last!="" and w.tick-p.updated<38:
		message=p.last
		color=Color("ffdf81")
	AtlasArt.write(self,message,Vector2(400,1029),22,color,1120,HORIZONTAL_ALIGNMENT_CENTER,false,4)
